extends Node3D
class_name GatherManager

## Round 39 Exterior 44-Node Interactive Gathering Manager.
## Spawns 44 distinct glowing 3D gathering nodes across all 5 exterior zones:
##   - herb (12): North Outskirts, West Emerald Forest Avenue, Emerald Highlands, North World Gate
##   - ore  (12): East Royal Trade Road, North Outskirts Ruins, Emerald Highlands, North World Gate
##   - crop (10): North Outskirts Wheat Terraces, East Orchard Road, West Woods
##   - sea  (10): South Bay White Sand Beaches, Coral Cliffs, Tidal Sanctuary
## Supports glowing pulse animation, depleted visual toggle, 180.0s auto-respawn,
## full respawn on Inn/Campfire rest (`respawn_all_nodes`), +15 bonus EXP, and RPGState sync.

signal node_gathered(info: Dictionary)

const RESPAWN_DURATION_S: float = 180.0
const BONUS_EXP_PER_GATHER: int = 15
const LAYER_SOLID: int = 2

var _root: Node3D = null
var _gather_root: Node3D = null
var _mats: Materials = null

var _anim_t: float = 0.0
var _total_gathers: int = 0
var _nodes: Array[Dictionary] = []
var _node_by_id: Dictionary = {}
var _halo_mat_cache: Dictionary = {}
var _halo_ring_mesh: ArrayMesh = null


func setup(root: Node3D, mats: Materials) -> void:
	_root = root
	_mats = mats
	_clear_state()


func build_all() -> void:
	if _root == null or _mats == null:
		return
	_clear_state()

	_gather_root = Node3D.new()
	_gather_root.name = "GatherNodes"
	_root.add_child(_gather_root)

	var specs: Array[Dictionary] = _get_node_specs()
	for idx: int in range(specs.size()):
		_spawn_gather_node(specs[idx], idx)


func _clear_state() -> void:
	if _gather_root != null and is_instance_valid(_gather_root):
		_gather_root.queue_free()
	_gather_root = null
	_anim_t = 0.0
	_total_gathers = 0
	_nodes.clear()
	_node_by_id.clear()


func update_distance_culling(ref_pos: Vector3) -> void:
	var ref_xz: Vector2 = Vector2(ref_pos.x, ref_pos.z)
	var max_sq: float = 115.0 * 115.0
	for entry: Dictionary in _nodes:
		var npos: Vector3 = entry.get("pos", Vector3.ZERO) as Vector3
		var show_node: bool = Vector2(npos.x, npos.z).distance_squared_to(ref_xz) <= max_sq
		entry["culled"] = not show_node
		var raw_root: Variant = entry.get("root_node", null)
		if raw_root != null and is_instance_valid(raw_root):
			var rn: Node3D = raw_root as Node3D
			if rn.visible != show_node:
				rn.visible = show_node


func step_animations(dt: float, elapsed: float = 0.0) -> void:
	var step_dt: float = clampf(dt, 0.0, 0.1)
	_anim_t = elapsed if elapsed > 0.0 else (_anim_t + step_dt)

	for entry: Dictionary in _nodes:
		var avail: bool = bool(entry.get("available", true))
		if not avail:
			var left: float = float(entry.get("respawn_left_s", 0.0)) - step_dt
			if left <= 0.0:
				_set_node_available(entry, true)
			else:
				entry["respawn_left_s"] = left
			continue

		if bool(entry.get("culled", false)):
			continue

		var ph: float = float(entry.get("phase", 0.0))
		var base_y: float = float(entry.get("glow_base_y", 0.35))
		var pulse: float = sin(_anim_t * 2.6 + ph)
		var raw_glow: Variant = entry.get("glow_node", null)
		if raw_glow != null and is_instance_valid(raw_glow):
			var gn: Node3D = raw_glow as Node3D
			gn.position.y = base_y + pulse * 0.045
			gn.rotation_degrees.y = wrapf(gn.rotation_degrees.y + 28.0 * step_dt, 0.0, 360.0)
			var sc_f: float = 1.0 + 0.06 * pulse
			gn.scale = Vector3(sc_f, sc_f, sc_f)
		var raw_ring: Variant = entry.get("halo_node", null)
		if raw_ring != null and is_instance_valid(raw_ring):
			var rn: Node3D = raw_ring as Node3D
			var rsc: float = 0.96 + 0.08 * cos(_anim_t * 2.4 + ph)
			rn.scale = Vector3(rsc, 1.0, rsc)


func get_nearest_gather_prompt(player_pos: Vector3, max_dist: float = 2.9) -> Dictionary:
	var best: Dictionary = {}
	var best_d: float = max_dist
	var p2: Vector2 = Vector2(player_pos.x, player_pos.z)

	for entry: Dictionary in _nodes:
		if not bool(entry.get("available", false)):
			continue
		var npos: Vector3 = entry.get("pos", Vector3.ZERO) as Vector3
		if absf(player_pos.y - npos.y) > 2.6:
			continue
		var d: float = Vector2(npos.x, npos.z).distance_to(p2)
		if d <= best_d:
			best_d = d
			best = {
				"id": str(entry.get("id", "")),
				"kind": str(entry.get("kind", "")),
				"name_zh": str(entry.get("name_zh", "")),
				"item_id": str(entry.get("item_id", "")),
				"item_name_zh": str(entry.get("item_name_zh", "")),
				"label": "[E] 采集 " + str(entry.get("name_zh", "")),
				"pos": npos,
				"dist": d,
			}
	return best


func try_gather(node_id: String, rpg_state: Node) -> Dictionary:
	if not _node_by_id.has(node_id):
		return {"ok": false, "reason": "not_found", "node_id": node_id}
	var entry: Dictionary = _node_by_id[node_id] as Dictionary
	if not bool(entry.get("available", false)):
		return {
			"ok": false,
			"reason": "depleted",
			"node_id": node_id,
			"respawn_left_s": float(entry.get("respawn_left_s", 0.0)),
		}

	var kind: String = str(entry.get("kind", "herb"))
	var name_zh: String = str(entry.get("name_zh", ""))
	var item_id: String = str(entry.get("item_id", ""))
	var item_name_zh: String = str(entry.get("item_name_zh", ""))
	var idx: int = int(entry.get("index", 0))
	var gather_cnt: int = int(entry.get("gather_count", 0))
	var min_q: int = int(entry.get("qty_min", 1))
	var max_q: int = int(entry.get("qty_max", 3))
	var qty: int = min_q + ((idx + gather_cnt + _total_gathers) % maxi(1, max_q - min_q + 1))
	qty = clampi(qty, 1, 3)

	if rpg_state != null:
		if rpg_state.has_method("add_item"):
			rpg_state.add_item(item_id, qty)
		if rpg_state.has_method("record_gather_stat"):
			rpg_state.record_gather_stat(kind, item_id, qty)
		if rpg_state.has_method("add_bonus_exp"):
			rpg_state.add_bonus_exp(BONUS_EXP_PER_GATHER)

	entry["gather_count"] = gather_cnt + 1
	_total_gathers += 1
	_set_node_available(entry, false)
	entry["respawn_left_s"] = RESPAWN_DURATION_S

	var info: Dictionary = {
		"ok": true,
		"node_id": node_id,
		"kind": kind,
		"name_zh": name_zh,
		"items": [
			{
				"item_id": item_id,
				"name_zh": item_name_zh,
				"qty": qty,
			}
		],
		"bonus_exp": BONUS_EXP_PER_GATHER,
	}
	node_gathered.emit(info)
	return info


func respawn_all_nodes() -> int:
	var restored: int = 0
	for entry: Dictionary in _nodes:
		if not bool(entry.get("available", true)):
			_set_node_available(entry, true)
			restored += 1
	return restored


func get_gather_markers() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in _nodes:
		out.append({
			"id": str(entry.get("id", "")),
			"kind": str(entry.get("kind", "")),
			"name_zh": str(entry.get("name_zh", "")),
			"pos": entry.get("pos", Vector3.ZERO) as Vector3,
			"available": bool(entry.get("available", true)),
		})
	return out


func get_gather_diagnostics() -> Dictionary:
	var avail_cnt: int = 0
	var depl_cnt: int = 0
	var by_kind: Dictionary = {"herb": 0, "ore": 0, "crop": 0, "sea": 0}
	for entry: Dictionary in _nodes:
		var k: String = str(entry.get("kind", "herb"))
		by_kind[k] = int(by_kind.get(k, 0)) + 1
		if bool(entry.get("available", true)):
			avail_cnt += 1
		else:
			depl_cnt += 1
	return {
		"total": _nodes.size(),
		"available": avail_cnt,
		"depleted": depl_cnt,
		"by_kind": by_kind,
		"total_gathers": _total_gathers,
		"respawn_duration_s": RESPAWN_DURATION_S,
	}


# ---------------------------------------------------------------------------
# 44-Node Exterior Distribution & 3D Craft Construction
# ---------------------------------------------------------------------------
func _set_node_available(entry: Dictionary, make_avail: bool) -> void:
	entry["available"] = make_avail
	if make_avail:
		entry["respawn_left_s"] = 0.0
	var raw_act: Variant = entry.get("active_group", null)
	if raw_act != null and is_instance_valid(raw_act):
		(raw_act as Node3D).visible = make_avail
	var raw_dep: Variant = entry.get("depleted_group", null)
	if raw_dep != null and is_instance_valid(raw_dep):
		(raw_dep as Node3D).visible = not make_avail
	var raw_gl: Variant = entry.get("glow_node", null)
	if raw_gl != null and is_instance_valid(raw_gl):
		(raw_gl as Node3D).visible = make_avail
	var raw_ring: Variant = entry.get("halo_node", null)
	if raw_ring != null and is_instance_valid(raw_ring):
		(raw_ring as Node3D).visible = make_avail


func _spawn_gather_node(spec: Dictionary, idx: int) -> void:
	var nid: String = str(spec["id"])
	var kind: String = str(spec["kind"])
	var pos: Vector3 = spec["pos"] as Vector3
	var name_zh: String = str(spec["name_zh"])
	var item_id: String = str(spec["item_id"])
	var item_name_zh: String = str(spec["item_name_zh"])

	var node_root: Node3D = Node3D.new()
	node_root.name = nid
	node_root.position = pos
	node_root.rotation_degrees.y = float((idx * 37) % 360)
	node_root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_gather_root.add_child(node_root)
	_mats.mark_no_batch(node_root)

	var active_grp: Node3D = Node3D.new()
	active_grp.name = "ActiveVisual"
	node_root.add_child(active_grp)

	var depleted_grp: Node3D = Node3D.new()
	depleted_grp.name = "DepletedVisual"
	depleted_grp.visible = false
	node_root.add_child(depleted_grp)

	var glow_col: Color = _resolve_glow_color(kind, item_id)
	var glow_mat: ShaderMaterial = _mats.get_world_mat(
		"plaster_sage_trim" if kind == "herb" else "plaster_warm_ochre",
		Vector2.ONE, glow_col, false, false, 1.45, glow_col
	)
	var dull_mat: ShaderMaterial = _mats.get_world_mat(
		"water_stone_moss", Vector2.ONE, Color(0.58, 0.56, 0.52), false, false
	)

	var halo_mi: MeshInstance3D = _make_halo_ring(kind, glow_col)
	halo_mi.name = "HaloRing"
	halo_mi.position = Vector3(0.0, 0.035, 0.0)
	node_root.add_child(halo_mi)

	var glow_piv: Node3D = Node3D.new()
	glow_piv.name = "GlowFocus"
	var glow_base_y: float = 0.42
	node_root.add_child(glow_piv)

	if kind == "herb":
		glow_base_y = 0.46
		_mats.add_solid_cylinder(active_grp, "MossMound", Vector3(0.0, -0.02, 0.0), 0.36, 0.14, "grass_terrace_wheat", 8, 1.4, Color(0.75, 0.96, 0.65), 0, false)
		for bi: int in range(4):
			var ba: float = float(bi) * TAU / 4.0 + 0.3
			_add_unbatched_box(active_grp, "Leaf_%d" % bi, Vector3(cos(ba) * 0.16, 0.24, sin(ba) * 0.16), Vector3(0.16, 0.40, 0.06), Vector3(-22.0, -rad_to_deg(ba), 0.0), "grass_terrace_wheat", Color(0.62, 1.05, 0.68))
		var bud: MeshInstance3D = MeshInstance3D.new()
		bud.name = "HerbGlowBud"
		bud.mesh = _mats._build_uv_box_mesh(Vector3(0.22, 0.24, 0.22), 0.5, 0.5, glow_mat)
		bud.rotation_degrees = Vector3(18.0, 45.0, 18.0)
		bud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glow_piv.add_child(bud)
		# Depleted visual: trimmed soil mound & stub
		_mats.add_solid_cylinder(depleted_grp, "DeplMound", Vector3(0.0, -0.02, 0.0), 0.34, 0.10, "dirt_path_moss", 8, 1.4, Color(0.62, 0.56, 0.48), 0, false)
		_add_unbatched_box(depleted_grp, "Stub", Vector3(0.0, 0.10, 0.0), Vector3(0.08, 0.12, 0.08), Vector3.ZERO, "timber_beam_dark", Color(0.65, 0.62, 0.54))
	elif kind == "ore":
		glow_base_y = 0.24
		_mats.add_solid_cylinder(active_grp, "OreBase", Vector3(0.0, -0.04, 0.0), 0.56, 0.24, "water_stone_moss", 10, 1.6, Color(0.62, 0.66, 0.58), 0, false)
		_mats.add_solid_cylinder(active_grp, "OreStrataMid", Vector3(-0.03, 0.12, 0.02), 0.38, 0.22, "cliff_rock_strata", 8, 1.4, Color(0.56, 0.59, 0.62), 0, false)
		_add_unbatched_box(active_grp, "OreRockL", Vector3(-0.24, 0.16, 0.12), Vector3(0.34, 0.22, 0.28), Vector3(12.0, 22.0, -24.0), "cliff_rock_strata", Color(0.60, 0.64, 0.66))
		_add_unbatched_box(active_grp, "OreRockR", Vector3( 0.22, 0.15, -0.14), Vector3(0.30, 0.20, 0.26), Vector3(-14.0, -34.0, 18.0), "cliff_rock_strata", Color(0.58, 0.62, 0.64))
		var cry_mat := StandardMaterial3D.new()
		cry_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cry_mat.albedo_color = Color(0.32, 0.90, 0.96, 0.78)
		cry_mat.roughness = 0.16
		cry_mat.metallic = 0.06
		cry_mat.emission_enabled = true
		cry_mat.emission = Color(0.18, 0.70, 0.80)
		cry_mat.emission_energy_multiplier = 0.92
		var shard_specs: Array = [
			[0.088, 0.64, Vector3(0.0, 0.04, 0.0), Vector3(4.0, 12.0, -6.0)],
			[0.068, 0.48, Vector3(0.14, 0.0, 0.08), Vector3(16.0, 48.0, -22.0)],
			[0.062, 0.42, Vector3(-0.13, 0.0, 0.07), Vector3(-18.0, 145.0, 20.0)],
			[0.056, 0.36, Vector3(0.02, 0.0, -0.14), Vector3(24.0, 255.0, 10.0)],
		]
		for ci: int in range(shard_specs.size()):
			var sp: Array = shard_specs[ci] as Array
			var shard: MeshInstance3D = MeshInstance3D.new()
			shard.name = "OreCrystal_%d" % ci
			shard.mesh = _build_hex_crystal_shard_mesh(float(sp[0]), float(sp[1]), cry_mat)
			shard.position = sp[2] as Vector3
			shard.rotation_degrees = sp[3] as Vector3
			shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			glow_piv.add_child(shard)
		_mats.add_solid_cylinder(depleted_grp, "DeplOre", Vector3(0.0, -0.03, 0.0), 0.44, 0.24, "cliff_rock_strata", 8, 1.6, Color(0.56, 0.58, 0.60), 0, false)
		_add_unbatched_box(depleted_grp, "DeplChip", Vector3(0.0, 0.20, 0.0), Vector3(0.26, 0.14, 0.24), Vector3(0.0, 22.0, 0.0), "cliff_rock_strata", Color(0.52, 0.54, 0.56))
	elif kind == "crop":
		glow_base_y = 0.50
		_mats.add_solid_cylinder(active_grp, "SoilMound", Vector3(0.0, -0.02, 0.0), 0.44, 0.12, "dirt_path_moss", 8, 1.4, Color(0.76, 0.66, 0.52), 0, false)
		for si: int in range(5):
			var sa: float = float(si) * TAU / 5.0
			_add_unbatched_box(active_grp, "Stalk_%d" % si, Vector3(cos(sa) * 0.14, 0.28, sin(sa) * 0.14), Vector3(0.09, 0.46, 0.09), Vector3(12.0 * sin(sa), rad_to_deg(sa), 12.0 * cos(sa)), "grass_terrace_wheat", Color(1.18, 1.06, 0.56) if item_id == "item_mat_sun_wheat" else Color(0.72, 0.98, 0.60))
		var fruit: MeshInstance3D = MeshInstance3D.new()
		fruit.name = "CropGlowCrown"
		fruit.mesh = _mats._build_uv_box_mesh(Vector3(0.24, 0.22, 0.24), 0.5, 0.5, glow_mat)
		fruit.rotation_degrees = Vector3(10.0, 35.0, 10.0)
		fruit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glow_piv.add_child(fruit)
		_mats.add_solid_cylinder(depleted_grp, "DeplSoil", Vector3(0.0, -0.02, 0.0), 0.42, 0.10, "dirt_path_moss", 8, 1.4, Color(0.58, 0.52, 0.44), 0, false)
	else:
		# sea: coastal pearl shell / coral crystal / driftwood bundle
		glow_base_y = 0.36
		_mats.add_solid_cylinder(active_grp, "SandRim", Vector3(0.0, -0.02, 0.0), 0.46, 0.12, "water_stone_moss", 8, 1.5, Color(0.84, 0.88, 0.86), 0, false)
		_add_unbatched_box(active_grp, "ShellBot", Vector3(0.0, 0.14, 0.0), Vector3(0.46, 0.12, 0.42), Vector3.ZERO, "curb_stone", Color(0.96, 0.92, 0.88))
		_add_unbatched_box(active_grp, "ShellTop", Vector3(0.0, 0.34, -0.18), Vector3(0.44, 0.10, 0.40), Vector3(-52.0, 0.0, 0.0), "curb_stone", Color(0.98, 0.94, 0.90))
		var orb: MeshInstance3D = MeshInstance3D.new()
		orb.name = "SeaGlowOrb"
		orb.mesh = _mats._build_uv_box_mesh(Vector3(0.20, 0.20, 0.20), 0.5, 0.5, glow_mat)
		orb.rotation_degrees = Vector3(25.0, 45.0, 25.0)
		orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glow_piv.add_child(orb)
		_mats.add_solid_cylinder(depleted_grp, "DeplSand", Vector3(0.0, -0.02, 0.0), 0.42, 0.10, "water_stone_moss", 8, 1.5, Color(0.66, 0.68, 0.68), 0, false)
		var empty_shell: MeshInstance3D = MeshInstance3D.new()
		empty_shell.name = "EmptyShell"
		empty_shell.mesh = _mats._build_uv_box_mesh(Vector3(0.40, 0.10, 0.36), 1.0, 1.0, dull_mat)
		empty_shell.position = Vector3(0.0, 0.12, 0.0)
		depleted_grp.add_child(empty_shell)

	glow_piv.position = Vector3(0.0, glow_base_y, 0.0)

	# Light ore base collider so player skirts around solid rock crystal without catching on herbs/crops
	if kind == "ore":
		var sb: StaticBody3D = StaticBody3D.new()
		sb.name = nid + "_Col"
		sb.collision_layer = LAYER_SOLID
		sb.collision_mask = 0
		var cs: CollisionShape3D = CollisionShape3D.new()
		cs.name = "Shape"
		var cy: CylinderShape3D = CylinderShape3D.new()
		cy.radius = 0.36
		cy.height = 0.56
		cs.shape = cy
		cs.position = Vector3(0.0, 0.28, 0.0)
		sb.add_child(cs)
		node_root.add_child(sb)

	var entry: Dictionary = {
		"id": nid,
		"index": idx,
		"kind": kind,
		"name_zh": name_zh,
		"item_id": item_id,
		"item_name_zh": item_name_zh,
		"qty_min": int(spec.get("qty_min", 1)),
		"qty_max": int(spec.get("qty_max", 3)),
		"pos": pos,
		"available": true,
		"respawn_left_s": 0.0,
		"gather_count": 0,
		"phase": float(idx) * 0.53,
		"glow_base_y": glow_base_y,
		"root_node": node_root,
		"active_group": active_grp,
		"depleted_group": depleted_grp,
		"glow_node": glow_piv,
		"halo_node": halo_mi,
	}
	_nodes.append(entry)
	_node_by_id[nid] = entry


func _add_unbatched_box(
	parent: Node3D, bname: String, pos: Vector3, sz: Vector3, rot_deg: Vector3, tex_key: String, tint: Color
) -> void:
	_mats.add_solid_prop_box(parent, bname, pos, sz, rot_deg, tex_key, 1.4, tint, 0, false)


func _get_cached_halo_mat(kind: String, fallback_col: Color) -> StandardMaterial3D:
	var k: String = kind if kind in ["herb", "ore", "crop", "sea"] else "herb"
	if _halo_mat_cache.has(k):
		return _halo_mat_cache[k] as StandardMaterial3D
	var kind_colors: Dictionary = {
		"herb": Color("#7CEB68"),
		"ore": Color("#6AE4FF"),
		"crop": Color("#FFE06A"),
		"sea": Color("#7AF2FF"),
	}
	var col: Color = kind_colors.get(k, fallback_col) as Color
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(col.r, col.g, col.b, 0.44)
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 1.15
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_halo_mat_cache[k] = mat
	return mat


func _make_halo_ring(kind: String, col: Color) -> MeshInstance3D:
	if _halo_ring_mesh == null:
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var segs: int = 16
		var r0: float = 0.38
		var r1: float = 0.52
		for si: int in range(segs):
			var a0: float = float(si) / float(segs) * TAU
			var a1: float = float(si + 1) / float(segs) * TAU
			var i0: Vector3 = Vector3(cos(a0) * r0, 0.0, sin(a0) * r0)
			var o0: Vector3 = Vector3(cos(a0) * r1, 0.0, sin(a0) * r1)
			var o1: Vector3 = Vector3(cos(a1) * r1, 0.0, sin(a1) * r1)
			var i1: Vector3 = Vector3(cos(a1) * r0, 0.0, sin(a1) * r0)
			st.set_normal(Vector3.UP)
			st.add_vertex(i0); st.add_vertex(o0); st.add_vertex(o1)
			st.add_vertex(i0); st.add_vertex(o1); st.add_vertex(i1)
		_halo_ring_mesh = st.commit()
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = _halo_ring_mesh
	mi.material_override = _get_cached_halo_mat(kind, col)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return mi


func _resolve_glow_color(kind: String, item_id: String) -> Color:
	if kind == "herb":
		if item_id == "item_mat_star_mint":
			return Color("#62F2D4")
		if item_id == "item_mat_cloud_lotus":
			return Color("#D6F6FF")
		return Color("#7CEB68")
	if kind == "ore":
		if item_id == "item_mat_wind_crystal":
			return Color("#6AE4FF")
		if item_id == "item_mat_sky_amber":
			return Color("#FFB848")
		return Color("#C6D8EE")
	if kind == "crop":
		if item_id == "item_mat_wild_berry":
			return Color("#FF6A8A")
		if item_id == "item_mat_golden_honey":
			return Color("#FFD24C")
		return Color("#FFE06A")
	if item_id == "item_mat_driftwood_spice":
		return Color("#F2A868")
	if item_id == "item_mat_coral_salt":
		return Color("#FFA2B8")
	return Color("#7AF2FF")


func _get_node_specs() -> Array[Dictionary]:
	return [
		# ==================== HERB (12) ====================
		{"id": "gather_herb_01", "kind": "herb", "pos": Vector3(-5.8,   9.0, -186.0), "item_id": "item_mat_wind_herb",   "item_name_zh": "风铃香草",   "name_zh": "风铃香草丛",   "qty_min": 1, "qty_max": 3},
		{"id": "gather_herb_02", "kind": "herb", "pos": Vector3(-22.0,  9.0, -170.0), "item_id": "item_mat_wind_herb",   "item_name_zh": "风铃香草",   "name_zh": "风铃香草丛",   "qty_min": 1, "qty_max": 3},
		{"id": "gather_herb_03", "kind": "herb", "pos": Vector3( 34.0,  9.0, -206.0), "item_id": "item_mat_star_mint",   "item_name_zh": "星辉薄荷草", "name_zh": "星辉薄荷丛",   "qty_min": 1, "qty_max": 3},
		{"id": "gather_herb_04", "kind": "herb", "pos": Vector3(-150.0, 9.0,   14.0), "item_id": "item_mat_wind_herb",   "item_name_zh": "风铃香草",   "name_zh": "风铃香草丛",   "qty_min": 2, "qty_max": 3},
		{"id": "gather_herb_05", "kind": "herb", "pos": Vector3(-155.0, 9.0,  -14.0), "item_id": "item_mat_star_mint",   "item_name_zh": "星辉薄荷草", "name_zh": "星辉薄荷丛",   "qty_min": 2, "qty_max": 3},
		{"id": "gather_herb_06", "kind": "herb", "pos": Vector3(-196.0, 9.0,   16.0), "item_id": "item_mat_wind_herb",   "item_name_zh": "风铃香草",   "name_zh": "风铃香草丛",   "qty_min": 1, "qty_max": 3},
		{"id": "gather_herb_07", "kind": "herb", "pos": Vector3(-214.0, 9.0,   9.5), "item_id": "item_mat_star_mint",   "item_name_zh": "星辉薄荷草", "name_zh": "星辉薄荷丛",   "qty_min": 1, "qty_max": 3},
		{"id": "gather_herb_08", "kind": "herb", "pos": Vector3(-124.0, 9.0,  -20.0), "item_id": "item_mat_wind_herb",   "item_name_zh": "风铃香草",   "name_zh": "风铃香草丛",   "qty_min": 1, "qty_max": 2},
		{"id": "gather_herb_09", "kind": "herb", "pos": Vector3(-16.0, 15.8, -342.0), "item_id": "item_mat_star_mint",   "item_name_zh": "星辉薄荷草", "name_zh": "星辉薄荷丛",   "qty_min": 1, "qty_max": 3},
		{"id": "gather_herb_10", "kind": "herb", "pos": Vector3(-36.0, 17.5, -384.0), "item_id": "item_mat_cloud_lotus", "item_name_zh": "云崖雪莲",   "name_zh": "云崖雪莲簇",   "qty_min": 1, "qty_max": 2},
		{"id": "gather_herb_11", "kind": "herb", "pos": Vector3(-29.0, 26.0, -432.0), "item_id": "item_mat_cloud_lotus", "item_name_zh": "云崖雪莲",   "name_zh": "云崖雪莲簇",   "qty_min": 1, "qty_max": 2},
		{"id": "gather_herb_12", "kind": "herb", "pos": Vector3( 16.0, 26.0, -482.0), "item_id": "item_mat_cloud_lotus", "item_name_zh": "云崖雪莲",   "name_zh": "云崖雪莲簇",   "qty_min": 1, "qty_max": 3},

		# ==================== ORE (12) ====================
		{"id": "gather_ore_01",  "kind": "ore",  "pos": Vector3(155.0,  9.0,  -14.0), "item_id": "item_mat_iron_ore",     "item_name_zh": "晨风精铁矿", "name_zh": "精铁矿脉",     "qty_min": 2, "qty_max": 3},
		{"id": "gather_ore_02",  "kind": "ore",  "pos": Vector3(163.5,  9.0,  -11.5), "item_id": "item_mat_wind_crystal", "item_name_zh": "风鸣原石",   "name_zh": "风鸣晶簇",     "qty_min": 1, "qty_max": 3},
		{"id": "gather_ore_03",  "kind": "ore",  "pos": Vector3(122.0,  9.0,  -22.0), "item_id": "item_mat_iron_ore",     "item_name_zh": "晨风精铁矿", "name_zh": "精铁矿脉",     "qty_min": 1, "qty_max": 3},
		{"id": "gather_ore_04",  "kind": "ore",  "pos": Vector3(204.0,  9.0,  -18.0), "item_id": "item_mat_wind_crystal", "item_name_zh": "风鸣原石",   "name_zh": "风鸣晶簇",     "qty_min": 1, "qty_max": 3},
		{"id": "gather_ore_05",  "kind": "ore",  "pos": Vector3(213.5,  9.0,   8.8), "item_id": "item_mat_wind_crystal", "item_name_zh": "风鸣原石",   "name_zh": "风鸣晶簇",     "qty_min": 1, "qty_max": 3},
		{"id": "gather_ore_06",  "kind": "ore",  "pos": Vector3(-28.0, 12.0, -264.0), "item_id": "item_mat_iron_ore",     "item_name_zh": "晨风精铁矿", "name_zh": "精铁矿脉",     "qty_min": 1, "qty_max": 2},
		{"id": "gather_ore_07",  "kind": "ore",  "pos": Vector3( 29.0, 12.0, -246.0), "item_id": "item_mat_wind_crystal", "item_name_zh": "风鸣原石",   "name_zh": "风鸣晶簇",     "qty_min": 1, "qty_max": 3},
		{"id": "gather_ore_08",  "kind": "ore",  "pos": Vector3( 14.0, 14.0, -334.0), "item_id": "item_mat_wind_crystal", "item_name_zh": "风鸣原石",   "name_zh": "风鸣晶簇",     "qty_min": 1, "qty_max": 3},
		{"id": "gather_ore_09",  "kind": "ore",  "pos": Vector3( 58.0, 14.0, -310.0), "item_id": "item_mat_iron_ore",     "item_name_zh": "晨风精铁矿", "name_zh": "精铁矿脉",     "qty_min": 1, "qty_max": 3},
		{"id": "gather_ore_10",  "kind": "ore",  "pos": Vector3( 44.0, 14.0, -400.0), "item_id": "item_mat_sky_amber",    "item_name_zh": "天穹琥珀矿", "name_zh": "天穹琥珀矿脉", "qty_min": 1, "qty_max": 2},
		{"id": "gather_ore_11",  "kind": "ore",  "pos": Vector3(-18.0, 26.0, -504.0), "item_id": "item_mat_sky_amber",    "item_name_zh": "天穹琥珀矿", "name_zh": "天穹琥珀矿脉", "qty_min": 1, "qty_max": 2},
		{"id": "gather_ore_12",  "kind": "ore",  "pos": Vector3( 29.0, 26.0, -422.0), "item_id": "item_mat_sky_amber",    "item_name_zh": "天穹琥珀矿", "name_zh": "天穹琥珀矿脉", "qty_min": 1, "qty_max": 2},

		# ==================== CROP (10) ====================
		{"id": "gather_crop_01", "kind": "crop", "pos": Vector3(-54.0, 11.4, -206.0), "item_id": "item_mat_sun_wheat",    "item_name_zh": "黄金晨麦穗", "name_zh": "黄金晨麦束",   "qty_min": 2, "qty_max": 3},
		{"id": "gather_crop_02", "kind": "crop", "pos": Vector3(-68.0, 11.4, -196.0), "item_id": "item_mat_sun_wheat",    "item_name_zh": "黄金晨麦穗", "name_zh": "黄金晨麦束",   "qty_min": 1, "qty_max": 3},
		{"id": "gather_crop_03", "kind": "crop", "pos": Vector3(-42.0, 11.4, -226.0), "item_id": "item_mat_sun_wheat",    "item_name_zh": "黄金晨麦穗", "name_zh": "黄金晨麦束",   "qty_min": 1, "qty_max": 3},
		{"id": "gather_crop_04", "kind": "crop", "pos": Vector3(-72.0, 13.8, -230.0), "item_id": "item_mat_golden_honey", "item_name_zh": "金风野花蜜", "name_zh": "金风蜂巢",     "qty_min": 1, "qty_max": 2},
		{"id": "gather_crop_05", "kind": "crop", "pos": Vector3( 28.0,  9.0, -186.0), "item_id": "item_mat_wild_berry",   "item_name_zh": "晨露野莓",   "name_zh": "晨露野莓灌木", "qty_min": 1, "qty_max": 3},
		{"id": "gather_crop_06", "kind": "crop", "pos": Vector3(132.0,  9.0,   18.0), "item_id": "item_mat_wild_berry",   "item_name_zh": "晨露野莓",   "name_zh": "晨露野莓灌木", "qty_min": 1, "qty_max": 3},
		{"id": "gather_crop_07", "kind": "crop", "pos": Vector3(172.0,  9.0,  -24.0), "item_id": "item_mat_golden_honey", "item_name_zh": "金风野花蜜", "name_zh": "金风蜂巢",     "qty_min": 1, "qty_max": 3},
		{"id": "gather_crop_08", "kind": "crop", "pos": Vector3(196.0,  9.0,   12.0), "item_id": "item_mat_wild_berry",   "item_name_zh": "晨露野莓",   "name_zh": "晨露野莓灌木", "qty_min": 1, "qty_max": 3},
		{"id": "gather_crop_09", "kind": "crop", "pos": Vector3(-136.0, 9.0,   24.0), "item_id": "item_mat_wild_berry",   "item_name_zh": "晨露野莓",   "name_zh": "晨露野莓灌木", "qty_min": 1, "qty_max": 3},
		{"id": "gather_crop_10", "kind": "crop", "pos": Vector3(-174.0, 9.0,  -24.0), "item_id": "item_mat_golden_honey", "item_name_zh": "金风野花蜜", "name_zh": "金风蜂巢",     "qty_min": 1, "qty_max": 2},

		# ==================== SEA (10) ====================
		{"id": "gather_sea_01",  "kind": "sea",  "pos": Vector3( 12.0,  0.85, 186.0), "item_id": "item_mat_sea_pearl",       "item_name_zh": "南湾珍珠贝",   "name_zh": "南湾珍珠贝群", "qty_min": 2, "qty_max": 3},
		{"id": "gather_sea_02",  "kind": "sea",  "pos": Vector3(-10.0,  0.85, 178.0), "item_id": "item_mat_coral_salt",      "item_name_zh": "碧海珊瑚粗盐", "name_zh": "珊瑚盐晶簇",   "qty_min": 1, "qty_max": 3},
		{"id": "gather_sea_03",  "kind": "sea",  "pos": Vector3(-34.0,  0.85, 188.0), "item_id": "item_mat_driftwood_spice", "item_name_zh": "海潮漂流木香", "name_zh": "潮汐漂流香木", "qty_min": 1, "qty_max": 3},
		{"id": "gather_sea_04",  "kind": "sea",  "pos": Vector3( 34.0,  0.85, 192.0), "item_id": "item_mat_sea_pearl",       "item_name_zh": "南湾珍珠贝",   "name_zh": "南湾珍珠贝群", "qty_min": 1, "qty_max": 3},
		{"id": "gather_sea_05",  "kind": "sea",  "pos": Vector3(-24.0,  0.85, 208.0), "item_id": "item_mat_coral_salt",      "item_name_zh": "碧海珊瑚粗盐", "name_zh": "珊瑚盐晶簇",   "qty_min": 1, "qty_max": 3},
		{"id": "gather_sea_06",  "kind": "sea",  "pos": Vector3(-64.0,  3.60, 228.0), "item_id": "item_mat_driftwood_spice", "item_name_zh": "海潮漂流木香", "name_zh": "潮汐漂流香木", "qty_min": 1, "qty_max": 2},
		{"id": "gather_sea_07",  "kind": "sea",  "pos": Vector3( 56.0,  4.80, 212.0), "item_id": "item_mat_coral_salt",      "item_name_zh": "碧海珊瑚粗盐", "name_zh": "珊瑚盐晶簇",   "qty_min": 1, "qty_max": 3},
		{"id": "gather_sea_08",  "kind": "sea",  "pos": Vector3( 74.0,  8.40, 220.0), "item_id": "item_mat_sea_pearl",       "item_name_zh": "南湾珍珠贝",   "name_zh": "南湾珍珠贝群", "qty_min": 1, "qty_max": 3},
		{"id": "gather_sea_09",  "kind": "sea",  "pos": Vector3( 20.0,  2.40, 272.0), "item_id": "item_mat_sea_pearl",       "item_name_zh": "南湾珍珠贝",   "name_zh": "南湾珍珠贝群", "qty_min": 1, "qty_max": 3},
		{"id": "gather_sea_10",  "kind": "sea",  "pos": Vector3(-20.0,  2.40, 272.0), "item_id": "item_mat_driftwood_spice", "item_name_zh": "海潮漂流木香", "name_zh": "潮汐漂流香木", "qty_min": 1, "qty_max": 2},
	]

func add_extra_gather_specs(specs: Array[Dictionary]) -> int:
	if _root == null or _mats == null or specs.is_empty():
		return 0
	if _gather_root == null or not is_instance_valid(_gather_root):
		_gather_root = Node3D.new()
		_gather_root.name = "GatherNodes"
		_root.add_child(_gather_root)

	var added: int = 0
	for spec: Dictionary in specs:
		var nid: String = str(spec.get("id", "")).strip_edges()
		if nid.is_empty() or _node_by_id.has(nid):
			continue
		_spawn_gather_node(spec, _nodes.size())
		added += 1
	return added


func _build_hex_crystal_shard_mesh(radius: float, height: float, mat: Material) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mid_y: float = height * 0.66
	var r_mid: float = radius * 0.76
	var tip: Vector3 = Vector3(0.0, height, 0.0)
	for i: int in range(6):
		var a0: float = float(i) / 6.0 * TAU
		var a1: float = float(i + 1) / 6.0 * TAU
		var b0 := Vector3(cos(a0) * radius, 0.0, sin(a0) * radius)
		var b1 := Vector3(cos(a1) * radius, 0.0, sin(a1) * radius)
		var m0 := Vector3(cos(a0) * r_mid, mid_y, sin(a0) * r_mid)
		var m1 := Vector3(cos(a1) * r_mid, mid_y, sin(a1) * r_mid)
		var n_side: Vector3 = (m0 - b0).cross(m1 - b0).normalized()
		st.set_normal(n_side); st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(b0)
		st.set_normal(n_side); st.set_uv(Vector2(0.0, 0.4)); st.add_vertex(m0)
		st.set_normal(n_side); st.set_uv(Vector2(1.0, 0.4)); st.add_vertex(m1)
		st.set_normal(n_side); st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(b0)
		st.set_normal(n_side); st.set_uv(Vector2(1.0, 0.4)); st.add_vertex(m1)
		st.set_normal(n_side); st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(b1)
		var n_tip: Vector3 = (tip - m0).cross(m1 - m0).normalized()
		st.set_normal(n_tip); st.set_uv(Vector2(0.0, 0.4)); st.add_vertex(m0)
		st.set_normal(n_tip); st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(tip)
		st.set_normal(n_tip); st.set_uv(Vector2(1.0, 0.4)); st.add_vertex(m1)
	var m: ArrayMesh = st.commit()
	if m != null and m.get_surface_count() > 0 and mat != null:
		m.surface_set_material(0, mat)
	return m
