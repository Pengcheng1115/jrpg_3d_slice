extends Node
class_name R34OutskirtsBuilder

## Round 34 Cross-Sea 4-Arch Stone Bridge & 5-Zone North Outskirts Ecosystem Builder.
## Builds cleanly north of Windbell City's open North Gate (z = -91.50..-290.00m):
##   A. Cross-Sea 4-Arch Stone Bridge (`NorthSeaGrandBridge`, z = -91.5 -> -153.8m, 8.0m wide):
##      12 disjoint tilted cobble slabs (Y = 9.025 -> 9.85m, slope <= 2.4 deg),
##      4 seabed piers (Y = -4.25m) with cutwaters & 5 arch-ribbed spans,
##      continuous 1.08m stone guardrails, 8 lamp-pillars, banners & bridgehead gateposts.
##   B. Grounded North Outskirts Mainland Plateau (x = -88..+88m, z = -153.5..-290.0m, Y_bot = -4.25m):
##      Strictly disjoint partition slabs (0 ZF2) + coastal sea-cliffs & rocky outcrops + 6.4m highway.
##   C. 5 Sculpted Outskirts Zones:
##      1. Bridgehead Caravan Waystation (East Caravan Wagon/Tents/Campfire + West Wayfarer Shelter)
##      2. West Golden Wheat Terraces (+9 -> +10.8 -> +12.2m) + ~3,200 3D Wheat Stalks + Farm Windmill
##      3. East Birch-Pine Brook Woods (7.9m emerald brook, coastal & spring waterfalls, 4.2m timber bridge,
##         28 spaced R28 trees, ~2,800 3D grass/wildflowers, cantilevered Cliff Panorama Overlook + Spyglass)
##      4. North Ancient Wind-Carved Ruins (+12.0m, grand stone steps, 8 fluted columns, archway, Rune Obelisk)
##      5. North Pass Reserved World-Exit (+12.5m, canyon cliffs, frontier timber archway & exit signpost)
##   D. 3 Outskirts Treasure Chests, 5 Outskirts NPCs, Caravan Shop & 3 Interactive Anchors.
##   E. Distance culling (`update_distance_culling`) & analytic `sample_ground_y(x, z)`.

const R27Props3D := preload("res://scripts/round27_nextgen/r27_prop_3d_library.gd")
const R28Trees := preload("res://scripts/round28_expanded_city/r28_tree_3d_library.gd")
const R30Kit := preload("res://scripts/round30_tiered_circular_city/r30_building_kit.gd")

const LAYER_WALKABLE: int = 1
const LAYER_SOLID: int = 2
const LAYER_GUARDRAIL: int = 32
const LAYER_CAMERA_WALL: int = 128

const BRIDGE_Z_START: float = -91.50
const BRIDGE_Z_END: float = -153.80
const BRIDGE_WIDTH: float = 8.00
const BRIDGE_BASE_Y: float = 9.025
const BRIDGE_CROWN_Y: float = 9.850

const SEABED_Y: float = -4.25
const WATER_Y: float = -0.70
const BASE_Y: float = 9.00
const WHEAT_T1_Y: float = 10.80
const WHEAT_T2_Y: float = 12.20
const VISTA_Y: float = 10.60
const RUINS_Y: float = 12.00
const PASS_Y: float = 12.50
const BROOK_BED_Y: float = 7.55
const BROOK_WATER_Y: float = 7.90

var _world_root: Node3D = null
var _root: Node3D = null
var _mats: R33Materials = null
var _contract: Dictionary = {}
var _r29_foliage_sh: Shader = null
var _foliage_mat_cache: Dictionary = {}

var _anim_t: float = 0.0
var _farm_windmill_rotor: Node3D = null
var _obelisk_crystal: MeshInstance3D = null
var _obelisk_light: OmniLight3D = null
var _water_mats: Array[ShaderMaterial] = []
var _flame_plumes: Array[Dictionary] = []
var _flicker_lights: Array[Dictionary] = []
var _outskirts_lights: Array[OmniLight3D] = []
var _foliage_chunks: Array[MultiMeshInstance3D] = []
var _foliage_visible: bool = true

var _npc_anchors: Array[Dictionary] = []
var _shop_anchors: Array[Dictionary] = []
var _interact_anchors: Array[Dictionary] = []
var _audit_items: Array[Dictionary] = []
var _treasure_chests: Array[Dictionary] = []
var _chest_by_id: Dictionary = {}
var _chest_anim_entries: Array[Dictionary] = []

var _wheat_tuft_count: int = 0
var _grass_tuft_count: int = 0
var _flower_tuft_count: int = 0
var _tree_count: int = 0
var _bridge_pier_count: int = 0


func setup(world_root: Node3D, mats: R33Materials, contract: Dictionary) -> void:
	_world_root = world_root
	_mats = mats
	_contract = contract
	_clear_state()


func build_all() -> void:
	if _world_root == null or _mats == null:
		return
	_clear_state()

	_root = Node3D.new()
	_root.name = "R34NorthOutskirts"
	_world_root.add_child(_root)
	_r29_foliage_sh = ResourceLoader.load("res://shaders/round29_circular_city/r29_foliage_3d.gdshader") as Shader

	_build_cross_sea_bridge()
	_build_mainland_plateaus_and_coast()
	_build_zone1_caravan_waystation()
	_build_zone2_wheat_terraces_and_mill()
	_build_zone3_brook_woods_and_vista()
	_build_zone4_ancient_ruins()
	_build_zone5_north_pass_and_perimeters()
	_build_outskirts_foliage_and_trees()
	_build_outskirts_treasure_chests()
	_register_outskirts_npcs_and_interactions()


func _clear_state() -> void:
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
	_root = null
	_anim_t = 0.0
	_farm_windmill_rotor = null
	_obelisk_crystal = null
	_obelisk_light = null
	_water_mats.clear()
	_flame_plumes.clear()
	_flicker_lights.clear()
	_outskirts_lights.clear()
	_foliage_chunks.clear()
	_foliage_mat_cache.clear()
	_foliage_visible = true
	_npc_anchors.clear()
	_shop_anchors.clear()
	_interact_anchors.clear()
	_audit_items.clear()
	_treasure_chests.clear()
	_chest_by_id.clear()
	_chest_anim_entries.clear()
	_wheat_tuft_count = 0
	_grass_tuft_count = 0
	_flower_tuft_count = 0
	_tree_count = 0
	_bridge_pier_count = 0


# ---------------------------------------------------------------------------
# Public Runtime & Query API (README_R34_INTERFACE Section 1.C)
# ---------------------------------------------------------------------------
func step_animations(dt: float, elapsed: float = 0.0) -> void:
	var step_dt: float = clampf(dt, 0.0, 0.1)
	_anim_t = elapsed if elapsed > 0.0 else (_anim_t + step_dt)

	for wm in _water_mats:
		if wm != null:
			wm.set_shader_parameter("u_anim_time", _anim_t)

	if _farm_windmill_rotor != null and is_instance_valid(_farm_windmill_rotor):
		_farm_windmill_rotor.rotate_z(deg_to_rad(-24.0) * step_dt)

	for fp in _flame_plumes:
		var raw_mi: Variant = fp.get("node", null)
		if raw_mi != null and is_instance_valid(raw_mi):
			var mi: MeshInstance3D = raw_mi as MeshInstance3D
			var ph: float = float(fp["phase"])
			var sy: float = 0.85 + 0.30 * sin(_anim_t * 8.2 + ph)
			var sxz: float = 0.90 + 0.16 * cos(_anim_t * 6.5 + ph * 1.3)
			mi.scale = Vector3(sxz, sy, sxz)
			mi.position = (fp["base_pos"] as Vector3) + Vector3(0.0, (sy - 1.0) * 0.12, 0.0)

	for fl in _flicker_lights:
		var raw_ol: Variant = fl.get("light", null)
		if raw_ol != null and is_instance_valid(raw_ol):
			var ol: OmniLight3D = raw_ol as OmniLight3D
			var base_e: float = float(fl["base_energy"])
			var ph: float = float(fl["phase"])
			var amp: float = float(fl.get("amp", 0.12))
			ol.light_energy = base_e * ((1.0 - amp) + amp * sin(_anim_t * 5.2 + ph))

	if _obelisk_crystal != null and is_instance_valid(_obelisk_crystal):
		_obelisk_crystal.rotation_degrees.y = wrapf(_obelisk_crystal.rotation_degrees.y + 32.0 * step_dt, 0.0, 360.0)
		_obelisk_crystal.position.y = 4.92 + sin(_anim_t * 2.1) * 0.08
	if _obelisk_light != null and is_instance_valid(_obelisk_light):
		_obelisk_light.light_energy = 1.90 + 0.35 * sin(_anim_t * 2.4)

	for ae in _chest_anim_entries:
		var is_open: bool = bool(ae.get("opened", false))
		var raw_piv: Variant = ae.get("lid_pivot", null)
		var cur_deg: float = float(ae.get("cur_deg", 0.0))
		var tgt_deg: float = float(ae.get("target_deg", 0.0))
		if raw_piv != null and is_instance_valid(raw_piv) and absf(cur_deg - tgt_deg) > 0.05:
			var piv: Node3D = raw_piv as Node3D
			cur_deg = move_toward(cur_deg, tgt_deg, 240.0 * step_dt)
			ae["cur_deg"] = cur_deg
			piv.rotation_degrees.x = cur_deg
		var cph: float = float(ae.get("phase", 0.0))
		var raw_gl: Variant = ae.get("light", null)
		if raw_gl != null and is_instance_valid(raw_gl):
			var gl: OmniLight3D = raw_gl as OmniLight3D
			var base_ce: float = 3.20 if is_open else 0.72
			gl.light_energy = base_ce * (0.88 + 0.12 * sin(_anim_t * 3.8 + cph))
		var raw_gem: Variant = ae.get("gem", null)
		if is_open and raw_gem != null and is_instance_valid(raw_gem):
			var gem: MeshInstance3D = raw_gem as MeshInstance3D
			gem.position.y = 0.62 + sin(_anim_t * 2.8 + cph) * 0.035
			gem.rotation_degrees.y = wrapf(gem.rotation_degrees.y + 55.0 * step_dt, 0.0, 360.0)
		if is_open:
			var sparkles: Array = ae.get("sparkles", []) as Array
			for si in range(sparkles.size()):
				var raw_sp: Variant = sparkles[si]
				if raw_sp != null and is_instance_valid(raw_sp):
					var sp: MeshInstance3D = raw_sp as MeshInstance3D
					var ft: float = fposmod(_anim_t * 0.65 + float(si) * 0.25 + cph * 0.1, 1.0)
					var ang: float = _anim_t * 2.1 + float(si) * 1.57 + cph
					sp.position = Vector3(cos(ang) * 0.25, 0.50 + ft * 0.72, sin(ang) * 0.17)
					sp.rotation_degrees.y = wrapf(sp.rotation_degrees.y + 110.0 * step_dt, 0.0, 360.0)
					sp.scale = Vector3.ONE * (0.65 + 0.55 * sin(ft * PI))


func update_distance_culling(player_pos: Vector3) -> void:
	var want_vis: bool = (player_pos.z <= -35.0)
	if want_vis == _foliage_visible:
		return
	_foliage_visible = want_vis
	for mmi in _foliage_chunks:
		if mmi != null and is_instance_valid(mmi):
			mmi.visible = want_vis


func sample_ground_y(x: float, z: float) -> float:
	if absf(x) <= 4.08 and z <= -91.45 and z >= -153.85:
		return _bridge_deck_y(z)
	if z > -153.50:
		return BASE_Y + 0.025 if absf(x) <= 4.10 else BASE_Y

	# Zone 5: North Pass & Ramp
	if z <= -279.00 and absf(x) <= 34.0:
		return PASS_Y
	if z >= -279.04 and z <= -276.00 and absf(x) <= 4.45:
		var tp: float = clampf((-276.00 - z) / 3.00, 0.0, 1.0)
		return lerpf(RUINS_Y, PASS_Y, tp)
	if z < -276.00 and absf(x) > 4.45 and absf(x) <= 34.0:
		return PASS_Y

	# Zone 4: Ancient Ruins & Grand Steps
	if absf(x) <= 34.0 and z >= -276.00 and z <= -236.00:
		return RUINS_Y
	if absf(x) <= 6.05 and z > -236.00 and z <= -222.20:
		var ts: float = clampf((-222.20 - z) / 13.80, 0.0, 1.0)
		return lerpf(BASE_Y + 0.025, RUINS_Y, ts)

	# Zone 2: Wheat Terraces & Ramps
	if x >= -51.00 and x <= -42.50 and z >= -232.60 and z <= -226.40:
		var t12: float = clampf((-42.50 - x) / 8.50, 0.0, 1.0)
		return lerpf(WHEAT_T1_Y, WHEAT_T2_Y, t12)
	if x >= -86.00 and x <= -51.00 and z >= -248.00 and z <= -216.00:
		return WHEAT_T2_Y
	if x >= -37.00 and x <= -27.50 and z >= -203.10 and z <= -196.90:
		var t01: float = clampf((-27.50 - x) / 9.50, 0.0, 1.0)
		return lerpf(BASE_Y, WHEAT_T1_Y, t01)
	if (x >= -86.00 and x <= -37.00 and z >= -216.00 and z <= -184.00) or (x >= -51.00 and x <= -37.00 and z >= -248.00 and z <= -216.00):
		return WHEAT_T1_Y

	if x < -34.00 and z < -248.00:
		return 12.60
	if x > 34.00 and z < -246.00:
		return 11.60

	# Zone 3: Vista Overlook, Ramp, Brook Timber Bridge & Brook Channel
	if x >= 53.80 and x <= 64.50 and z >= -163.50 and z <= -150.20:
		return VISTA_Y + (0.025 if z > -153.50 else 0.0)
	if x >= 46.00 and x <= 53.80 and z >= -163.50 and z <= -158.50:
		var tv: float = clampf((x - 46.00) / 7.80, 0.0, 1.0)
		return lerpf(BASE_Y, VISTA_Y, tv)
	if x >= 45.00 and x <= 59.00 and z >= -198.15 and z <= -193.85:
		var tb: float = clampf((x - 45.00) / 14.00, 0.0, 1.0)
		return 9.035 + 0.615 * sin(tb * PI)
	if z >= -246.00 and z <= -153.50 and absf(x - _brook_cx(z)) <= 2.28:
		return BROOK_BED_Y

	if (absf(x) <= 3.22 and z >= -223.84 and z <= -153.50) or (absf(x) <= 12.00 and z >= -236.00 and z <= -223.84):
		return BASE_Y + 0.025
	return BASE_Y


func get_npc_anchors() -> Array[Dictionary]:
	return _npc_anchors.duplicate(true)


func get_shop_anchors() -> Array[Dictionary]:
	return _shop_anchors.duplicate(true)


func get_interact_anchors() -> Array[Dictionary]:
	return _interact_anchors.duplicate(true)


func get_audit_items() -> Array[Dictionary]:
	return _audit_items.duplicate(true)


func get_treasure_chests() -> Array[Dictionary]:
	return _treasure_chests.duplicate()


func open_treasure_chest(cid: String) -> Dictionary:
	if not _chest_by_id.has(cid):
		return {}
	var cd: Dictionary = _chest_by_id[cid] as Dictionary
	var already_open: bool = bool(cd.get("opened", false))
	cd["opened"] = true
	for ae in _chest_anim_entries:
		if str(ae.get("id", "")) == cid:
			ae["target_deg"] = -105.0
			ae["opened"] = true
			_reveal_chest_visuals(ae, false)
	var out: Dictionary = cd.duplicate()
	out["already_opened"] = already_open
	return out


func force_open_instant(cid: String) -> void:
	var res: Dictionary = open_treasure_chest(cid)
	if res.is_empty():
		return
	for ae in _chest_anim_entries:
		if str(ae.get("id", "")) == cid:
			ae["cur_deg"] = -105.0
			ae["target_deg"] = -105.0
			var raw_piv: Variant = ae.get("lid_pivot", null)
			if raw_piv != null and is_instance_valid(raw_piv):
				var piv: Node3D = raw_piv as Node3D
				piv.rotation_degrees.x = -105.0
			_reveal_chest_visuals(ae, true)


func get_outskirts_stats() -> Dictionary:
	return {
		"bridge_length_m": snappedf(absf(BRIDGE_Z_END - BRIDGE_Z_START), 0.1),
		"bridge_piers": _bridge_pier_count,
		"wheat_tufts": _wheat_tuft_count,
		"grass_tufts": _grass_tuft_count,
		"flower_tufts": _flower_tuft_count,
		"trees": _tree_count,
		"outskirts_npcs": _npc_anchors.size(),
		"outskirts_chests": _treasure_chests.size(),
		"has_north_pass_exit": true,
		"zones_built": 5,
	}


func get_outskirts_lights() -> Array[OmniLight3D]:
	return _outskirts_lights.duplicate()


# ---------------------------------------------------------------------------
# Internal Geometry & Helpers
# ---------------------------------------------------------------------------
func _make_group(gname: String) -> Node3D:
	var n: Node3D = Node3D.new()
	n.name = gname
	_root.add_child(n)
	return n


func _record_audit(id_str: String, cat: String, pos: Vector3, size: Vector3, floor_y: float, node: Node3D = null) -> void:
	_audit_items.append({
		"id": id_str,
		"category": cat,
		"pos": pos,
		"size": size,
		"floor_y": floor_y,
		"yaw": node.rotation_degrees.y if node != null else 0.0,
		"node": node,
	})


func _register_light(ol: OmniLight3D, flickers: bool = false, amp: float = 0.08, phase: float = 0.0) -> void:
	_outskirts_lights.append(ol)
	if flickers:
		_flicker_lights.append({"light": ol, "base_energy": ol.light_energy, "amp": amp, "phase": phase})


func _bridge_deck_y(z: float) -> float:
	var u: float = clampf((BRIDGE_Z_START - z) / (BRIDGE_Z_START - BRIDGE_Z_END), 0.0, 1.0)
	return BRIDGE_BASE_Y + (BRIDGE_CROWN_Y - BRIDGE_BASE_Y) * sin(u * PI)


func _brook_cx(z: float) -> float:
	if z <= -180.0:
		return 52.0
	if z >= -166.0:
		return 50.0
	var t: float = (z + 180.0) / 14.0
	var sm: float = t * t * (3.0 - 2.0 * t)
	return lerpf(52.0, 50.0, sm)


func _build_convex_8pt_prism(
	parent: Node3D,
	node_name: String,
	pts: Array[Vector3],
	tex_key: String,
	tile_m: float,
	tint: Color,
	col_layer: int,
	static_batch: bool = true
) -> MeshInstance3D:
	# pts[0..3] = back/west quad (-z or -x): [bot_a, bot_b, top_b, top_a]
	# pts[4..7] = front/east quad (+z or +x): [bot_a, bot_b, top_b, top_a]
	# Matches exact CW winding of R27HD2DMaterials._build_uv_box_mesh!
	# Center mi + sb at the 8-point centroid so flush_batch() assigns true spatial (cix, ciz) chunks!
	var center: Vector3 = Vector3.ZERO
	for pt in pts:
		center += pt
	if not pts.is_empty():
		center /= float(pts.size())
	var local_pts: Array[Vector3] = []
	for pt in pts:
		local_pts.append(pt - center)

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var safe_tile: float = maxf(0.25, tile_m)

	var faces: Array[Array] = [
		[pts[5], pts[6], pts[2], pts[1]],
		[pts[0], pts[3], pts[7], pts[4]],
		[pts[3], pts[2], pts[6], pts[7]],
		[pts[4], pts[5], pts[1], pts[0]],
		[pts[4], pts[7], pts[6], pts[5]],
		[pts[1], pts[2], pts[3], pts[0]],
	]
	for fi in range(faces.size()):
		var f: Array = faces[fi]
		var p0: Vector3 = f[0] as Vector3
		var p1: Vector3 = f[1] as Vector3
		var p2: Vector3 = f[2] as Vector3
		var p3: Vector3 = f[3] as Vector3
		var nrm: Vector3 = (p2 - p0).cross(p1 - p0)
		if nrm.length_squared() < 1e-8:
			continue
		nrm = nrm.normalized()
		var uv0: Vector2
		var uv1: Vector2
		var uv2: Vector2
		var uv3: Vector2
		if absf(nrm.y) >= 0.72:
			uv0 = Vector2(p0.x / safe_tile, p0.z / safe_tile)
			uv1 = Vector2(p1.x / safe_tile, p1.z / safe_tile)
			uv2 = Vector2(p2.x / safe_tile, p2.z / safe_tile)
			uv3 = Vector2(p3.x / safe_tile, p3.z / safe_tile)
		elif absf(nrm.x) >= 0.72:
			uv0 = Vector2(p0.z / safe_tile, -p0.y / safe_tile)
			uv1 = Vector2(p1.z / safe_tile, -p1.y / safe_tile)
			uv2 = Vector2(p2.z / safe_tile, -p2.y / safe_tile)
			uv3 = Vector2(p3.z / safe_tile, -p3.y / safe_tile)
		else:
			uv0 = Vector2(p0.x / safe_tile, -p0.y / safe_tile)
			uv1 = Vector2(p1.x / safe_tile, -p1.y / safe_tile)
			uv2 = Vector2(p2.x / safe_tile, -p2.y / safe_tile)
			uv3 = Vector2(p3.x / safe_tile, -p3.y / safe_tile)
		_mats._emit_quad_uv(st, p0 - center, p1 - center, p2 - center, p3 - center, nrm, uv0, uv1, uv2, uv3)

	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	if mesh != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, _mats.get_world_mat(tex_key, Vector2.ONE, tint, false, false))

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.position = center
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	_mats._register_mesh_for_batch(mi, static_batch)

	if col_layer != 0:
		var sb: StaticBody3D = StaticBody3D.new()
		sb.name = node_name + "_Col"
		sb.collision_layer = col_layer
		sb.collision_mask = 0
		var cs: CollisionShape3D = CollisionShape3D.new()
		cs.name = "Shape"
		var shp: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
		shp.points = PackedVector3Array(local_pts)
		cs.shape = shp
		sb.add_child(cs)
		mi.add_child(sb)
		_mats._register_collider_for_batch(sb, static_batch)
	return mi


func _add_grounded_box(
	parent: Node3D,
	node_name: String,
	x0: float, x1: float,
	z0: float, z1: float,
	y_bot: float, y_top: float,
	tex_key: String,
	tile_m: float = 4.2,
	tint: Color = Color.WHITE,
	col_layer: int = LAYER_WALKABLE
) -> MeshInstance3D:
	var w: float = absf(x1 - x0)
	var d: float = absf(z1 - z0)
	var h: float = absf(y_top - y_bot)
	var ctr: Vector3 = Vector3((x0 + x1) * 0.5, (y_bot + y_top) * 0.5, (z0 + z1) * 0.5)
	return _mats.add_solid_prop_box(
		parent, node_name, ctr, Vector3(w, h, d), Vector3.ZERO,
		tex_key, tile_m, tint, col_layer, true
	)


func _add_sloped_z_slab(
	parent: Node3D, node_name: String,
	x0: float, x1: float, z_south: float, z_north: float,
	y_top_s: float, y_top_n: float, y_bot_s: float, y_bot_n: float,
	tex_key: String, tile_m: float, tint: Color, col_layer: int
) -> MeshInstance3D:
	var pts: Array[Vector3] = [
		Vector3(x0, y_bot_n, z_north),
		Vector3(x1, y_bot_n, z_north),
		Vector3(x1, y_top_n, z_north),
		Vector3(x0, y_top_n, z_north),
		Vector3(x0, y_bot_s, z_south),
		Vector3(x1, y_bot_s, z_south),
		Vector3(x1, y_top_s, z_south),
		Vector3(x0, y_top_s, z_south),
	]
	return _build_convex_8pt_prism(parent, node_name, pts, tex_key, tile_m, tint, col_layer, true)


func _add_sloped_x_slab(
	parent: Node3D, node_name: String,
	x_west: float, x_east: float, z_north: float, z_south: float,
	y_top_w: float, y_top_e: float, y_bot_w: float, y_bot_e: float,
	tex_key: String, tile_m: float, tint: Color, col_layer: int
) -> MeshInstance3D:
	var pts: Array[Vector3] = [
		Vector3(x_west, y_bot_w, z_north),
		Vector3(x_east, y_bot_e, z_north),
		Vector3(x_east, y_top_e, z_north),
		Vector3(x_west, y_top_w, z_north),
		Vector3(x_west, y_bot_w, z_south),
		Vector3(x_east, y_bot_e, z_south),
		Vector3(x_east, y_top_e, z_south),
		Vector3(x_west, y_top_w, z_south),
	]
	return _build_convex_8pt_prism(parent, node_name, pts, tex_key, tile_m, tint, col_layer, true)


func _add_split_rail_fence(
	parent: Node3D, prefix: String, p0: Vector3, p1: Vector3,
	col_layer: int = LAYER_SOLID | LAYER_GUARDRAIL
) -> void:
	var delta: Vector3 = p1 - p0
	var length: float = Vector2(delta.x, delta.z).length()
	if length < 0.4:
		return
	var yaw: float = rad_to_deg(atan2(-delta.z, delta.x))
	var mid: Vector3 = (p0 + p1) * 0.5
	var n_posts: int = maxi(2, int(ceil(length / 2.6)) + 1)
	for pi in range(n_posts):
		var pp: Vector3 = p0.lerp(p1, float(pi) / float(n_posts - 1))
		_mats.add_solid_prop_box(
			parent, "%s_Post_%d" % [prefix, pi],
			Vector3(pp.x, pp.y + 0.50, pp.z), Vector3(0.20, 1.08, 0.20),
			Vector3(0.0, yaw, 0.0), "timber_beam_dark", 1.8, Color.WHITE, col_layer, true
		)
	for ry_off: float in [0.46, 0.88]:
		_mats.add_solid_prop_box(
			parent, "%s_Rail_%d" % [prefix, int(ry_off * 100.0)],
			Vector3(mid.x, mid.y + ry_off, mid.z), Vector3(maxf(0.2, length - 0.14), 0.14, 0.14),
			Vector3(0.0, yaw, 0.0), "wood_oak_furniture", 2.0, Color(0.95, 0.88, 0.78), col_layer, true
		)


func _add_outskirts_lantern_post(
	parent: Node3D, lname: String, base_pos: Vector3, yaw_deg: float = 0.0,
	add_light: bool = true, energy: float = 1.45, range_m: float = 12.5, phase: float = 0.0
) -> void:
	var g: Node3D = Node3D.new()
	g.name = lname
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)

	_mats.add_solid_prop_box(g, "Plinth", Vector3(0.0, 0.28, 0.0), Vector3(0.46, 0.56, 0.46), Vector3.ZERO, "stone_foundation", 2.0, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "Post", Vector3(0.0, 0.50, 0.0), 0.11, 2.55, "timber_beam_dark", 8, 2.0, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "Arm", Vector3(0.0, 2.98, 0.16), Vector3(0.14, 0.14, 0.52), Vector3.ZERO, "timber_beam_dark", 1.5, Color.WHITE, LAYER_SOLID, true)
	var c0: int = g.get_child_count()
	R27Props3D.add_3d_lantern(g, _mats, "Lantern3D", Vector3(0.0, 2.38, 0.34), 0.46, 0.56, 1.45, true)
	for ci in range(c0, g.get_child_count()):
		_rename_child_meshes_prefix(g.get_child(ci), "Lantern_")

	if add_light:
		var ol: OmniLight3D = OmniLight3D.new()
		ol.name = "LampLight"
		ol.position = Vector3(0.0, 2.66, 0.34)
		ol.light_color = Color("#FFD288")
		ol.light_energy = energy
		ol.omni_range = range_m
		ol.omni_attenuation = 1.25
		ol.shadow_enabled = false
		g.add_child(ol)
		_register_light(ol, true, 0.07, phase)
	_record_audit(lname.to_lower(), "prop", base_pos, Vector3(0.48, 3.1, 0.48), base_pos.y, g)


func _rename_child_meshes_prefix(node: Node, prefix: String) -> void:
	if node == null:
		return
	for ch in node.get_children():
		if ch is MeshInstance3D:
			var mi: MeshInstance3D = ch as MeshInstance3D
			if not mi.name.begins_with(prefix):
				mi.name = prefix + mi.name
		_rename_child_meshes_prefix(ch, prefix)


func _add_outskirts_boulder(
	parent: Node3D, bname: String, pos: Vector3, scale_v: Vector3, yaw_deg: float,
	large: bool, wet_y: float, floor_y: float = -999.0
) -> void:
	var tri: ShaderMaterial = _mats.get_triplanar_cliff_mat(
		0.64, Color(0.84, 0.86, 0.88), Color(0.56, 0.76, 0.42),
		wet_y, 0.0, Color(0.45, 0.58, 0.72), 0.28
	)
	var b_inst: Node3D = _mats.add_r27_glb_instance(
		parent, bname, "river_boulder_b.glb" if large else "river_boulder_a.glb",
		pos, scale_v, yaw_deg, {"_all": tri}, true, true
	)
	var found_bmi: bool = false
	var stack: Array[Node] = [b_inst]
	while not stack.is_empty():
		var cur_n: Node = stack.pop_back() as Node
		for ch in cur_n.get_children():
			stack.append(ch)
		if cur_n is MeshInstance3D:
			var bmi: MeshInstance3D = cur_n as MeshInstance3D
			if bmi.mesh != null:
				var la: AABB = bmi.mesh.get_aabb()
				var rel_xf: Transform3D = Transform3D.IDENTITY
				var pnode: Node = bmi
				while pnode != null and pnode != parent:
					if pnode is Node3D:
						rel_xf = (pnode as Node3D).transform * rel_xf
					pnode = pnode.get_parent()
				var col_ctr: Vector3 = rel_xf * la.get_center()
				var sx: float = rel_xf.basis.x.length()
				var sy: float = rel_xf.basis.y.length()
				var sz: float = rel_xf.basis.z.length()
				var sb: StaticBody3D = StaticBody3D.new()
				sb.name = bname + "_Col"
				sb.transform = Transform3D(rel_xf.basis.orthonormalized(), col_ctr)
				sb.collision_layer = LAYER_SOLID
				sb.collision_mask = 0
				parent.add_child(sb)
				var cs: CollisionShape3D = CollisionShape3D.new()
				cs.name = "Shape"
				var bx: BoxShape3D = BoxShape3D.new()
				bx.size = Vector3(la.size.x * sx + 0.34, la.size.y * sy + 0.34, la.size.z * sz + 0.34)
				cs.shape = bx
				sb.add_child(cs)
				_mats._register_collider_for_batch(sb, true)
				found_bmi = true
	if not found_bmi:
		_mats.add_world_collider_box(
			parent, bname + "_Col", pos + Vector3(0.0, scale_v.y * 1.15, 0.0),
			Vector3(4.2 * scale_v.x, 3.2 * scale_v.y, 4.2 * scale_v.z), yaw_deg, LAYER_SOLID, true
		)
	var fy: float = pos.y if floor_y < -500.0 else floor_y
	_record_audit("boulder_" + bname.to_lower(), "prop", Vector3(pos.x, fy, pos.z), Vector3(2.2 * scale_v.x, 1.6 * scale_v.y, 2.2 * scale_v.z), fy, b_inst)


func _upgrade_foliage_to_r29_low_sway(root: Node) -> void:
	if root == null:
		return
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		for ch in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			mi.visibility_range_end = 0.0
			mi.visibility_range_end_margin = 0.0
			mi.visibility_range_begin = 0.0
			mi.visibility_range_begin_margin = 0.0
			if _r29_foliage_sh == null or mi.mesh == null:
				continue
			for si in range(mi.mesh.get_surface_count()):
				var sm: Material = mi.get_surface_override_material(si)
				if sm == null:
					sm = mi.mesh.surface_get_material(si)
				if sm is ShaderMaterial:
					var shm: ShaderMaterial = sm as ShaderMaterial
					if shm.shader != null and ("r28_foliage_3d" in shm.shader.resource_path or "r29_foliage_3d" in shm.shader.resource_path):
						var rid_k: int = shm.get_rid().get_id()
						if not _foliage_mat_cache.has(rid_k):
							var dup: ShaderMaterial = shm.duplicate() as ShaderMaterial
							dup.shader = _r29_foliage_sh
							dup.set_shader_parameter(&"wind_sway", minf(float(dup.get_shader_parameter(&"wind_sway")), 0.010))
							dup.set_shader_parameter(&"wind_speed", 0.85)
							dup.set_shader_parameter(&"normal_strength", minf(float(dup.get_shader_parameter(&"normal_strength")), 0.46))
							dup.set_shader_parameter(&"roughness_base", maxf(float(dup.get_shader_parameter(&"roughness_base")), 0.48))
							_foliage_mat_cache[rid_k] = dup
						mi.set_surface_override_material(si, _foliage_mat_cache[rid_k] as Material)


# ---------------------------------------------------------------------------
# A. Cross-Sea 4-Arch Stone Bridge (NorthSeaGrandBridge, z = -91.5 -> -153.8)
# ---------------------------------------------------------------------------
func _build_cross_sea_bridge() -> void:
	var g: Node3D = _make_group("NorthSeaGrandBridge")
	var n_segs: int = 12
	var total_len: float = BRIDGE_Z_START - BRIDGE_Z_END
	var seg_len: float = total_len / float(n_segs)
	var half_w: float = BRIDGE_WIDTH * 0.5
	var deck_thick: float = 0.48

	# 1. 12 contiguous tilted cobble deck slabs + side fascia + 1.08m parapet guardrails
	for si in range(n_segs):
		var zs: float = BRIDGE_Z_START - float(si) * seg_len
		var zn: float = BRIDGE_Z_START - float(si + 1) * seg_len + 0.004
		var ys: float = _bridge_deck_y(zs)
		var yn: float = _bridge_deck_y(zn)

		_add_sloped_z_slab(
			g, "Bridge_DeckSlab_%d" % si,
			-half_w, half_w, zs, zn, ys, yn, ys - deck_thick, yn - deck_thick,
			"cobble_street", 3.6, Color(1.01, 0.99, 0.95), LAYER_WALKABLE
		)

		for sgn: float in [-1.0, 1.0]:
			var tag: String = "W" if sgn < 0.0 else "E"
			var fx0: float = -4.22 if sgn < 0.0 else 4.02
			var fx1: float = -4.02 if sgn < 0.0 else 4.22
			_add_sloped_z_slab(
				g, "Bridge_Fascia%s_%d" % [tag, si],
				fx0, fx1, zs, zn, ys + 0.02, yn + 0.02, ys - 0.56, yn - 0.56,
				"curb_stone", 2.8, Color(0.95, 0.93, 0.89), LAYER_SOLID
			)

			var px0: float = -3.96 if sgn < 0.0 else 3.64
			var px1: float = -3.64 if sgn < 0.0 else 3.96
			_add_sloped_z_slab(
				g, "Bridge_Guardrail%s_%d" % [tag, si],
				px0, px1, zs, zn, ys + 0.94, yn + 0.94, ys, yn,
				"stone_foundation", 2.8, Color(0.96, 0.94, 0.90), LAYER_SOLID | LAYER_GUARDRAIL
			)
			var cx0: float = -4.04 if sgn < 0.0 else 3.60
			var cx1: float = -3.60 if sgn < 0.0 else 4.04
			_add_sloped_z_slab(
				g, "Bridge_RailCap%s_%d" % [tag, si],
				cx0, cx1, zs, zn, ys + 1.08, yn + 1.08, ys + 0.94, yn + 0.94,
				"curb_stone", 2.4, Color(1.03, 1.00, 0.95), LAYER_SOLID | LAYER_GUARDRAIL
			)

	# 2. 4 Monumental Stone Piers grounded in seabed (-4.25m) with triangular Cutwaters
	var pier_zs: Array[float] = [-104.0, -116.5, -129.0, -141.5]
	_bridge_pier_count = pier_zs.size()
	for pi in range(pier_zs.size()):
		var pz: float = pier_zs[pi]
		var dy: float = _bridge_deck_y(pz)
		var pier_top: float = dy - 0.52

		_add_grounded_box(
			g, "BridgePier_Footing_%d" % pi,
			-4.65, 4.65, pz - 1.45, pz + 1.45, SEABED_Y, -0.80,
			"water_stone_moss", 3.6, Color(0.84, 0.88, 0.88), LAYER_SOLID
		)
		_add_grounded_box(
			g, "BridgePier_Shaft_%d" % pi,
			-4.30, 4.30, pz - 1.10, pz + 1.10, -0.74, pier_top,
			"stone_foundation", 3.6, Color(0.94, 0.92, 0.88), LAYER_SOLID
		)
		for sgn: float in [-1.0, 1.0]:
			var tag: String = "W" if sgn < 0.0 else "E"
			var cx: float = sgn * 5.20
			_mats.add_solid_prop_box(
				g, "BridgePier_Cutwater%s_%d" % [tag, pi],
				Vector3(cx, (-4.20 + 2.60) * 0.5, pz), Vector3(1.10, 2.60 - (-4.20), 1.30),
				Vector3(0.0, 45.0, 0.0), "water_stone_moss", 2.8, Color(0.82, 0.86, 0.86), LAYER_SOLID, true
			)
			_mats.add_solid_prop_box(
				g, "BridgePier_CutCap%s_%d" % [tag, pi],
				Vector3(cx, 2.80, pz), Vector3(1.24, 0.36, 1.44),
				Vector3(0.0, 45.0, 0.0), "curb_stone", 2.4, Color(0.98, 0.95, 0.90), LAYER_SOLID, true
			)
			# Lamp-pillar corbel + 3D stone lamp-pillar + banner
			var lx: float = sgn * 3.84
			_mats.add_solid_prop_box(
				g, "BridgeLampPillar_%s_%d" % [tag, pi],
				Vector3(lx, dy + 1.15, pz), Vector3(0.56, 2.46, 0.56), Vector3.ZERO,
				"curb_stone", 2.0, Color(0.99, 0.96, 0.91), LAYER_SOLID | LAYER_GUARDRAIL, true
			)
			var c_l: int = g.get_child_count()
			R27Props3D.add_3d_lantern(g, _mats, "BridgeLantern_%s_%d" % [tag, pi], Vector3(lx, dy + 2.38, pz), 0.50, 0.62, 1.65, true)
			for ci in range(c_l, g.get_child_count()):
				_rename_child_meshes_prefix(g.get_child(ci), "Lantern_")
			if (pi % 2 == 0 and sgn < 0.0) or (pi % 2 == 1 and sgn > 0.0):
				var bl: OmniLight3D = OmniLight3D.new()
				bl.name = "BridgeLight_%s_%d" % [tag, pi]
				bl.position = Vector3(lx, dy + 2.68, pz)
				bl.light_color = Color("#FFD288")
				bl.light_energy = 1.50
				bl.omni_range = 13.5
				bl.omni_attenuation = 1.25
				bl.shadow_enabled = false
				g.add_child(bl)
				_register_light(bl, true, 0.06, float(pi) * 1.1)
			if pi in [1, 2]:
				var c_b: int = g.get_child_count()
				R30Kit.add_pennant_banner(g, _mats, "BridgeBanner_%s_%d" % [tag, pi], Vector3(sgn * 4.42, dy + 0.50, pz), 0.76, 1.55, 90.0 * -sgn, "crimson_gold", true)
				for ci in range(c_b, g.get_child_count()):
					_rename_child_meshes_prefix(g.get_child(ci), "Banner_")
		_record_audit("bridge_pier_%d" % pi, "landmark", Vector3(0.0, -0.80, pz), Vector3(8.6, 9.0, 2.2), -0.80, g)

	# 3. 5 Smooth Continuous Stone Arch Spans under the bridge deck (11 convex voussoirs per span, 0 gaps, 0 ZF2)
	var span_bounds: Array[float] = [-91.50, -104.0, -116.5, -129.0, -141.5, -153.80]
	for ai in range(span_bounds.size() - 1):
		var z_a: float = -93.00 if ai == 0 else (span_bounds[ai] - 0.85)
		var z_b: float = -153.65 if ai == (span_bounds.size() - 2) else (span_bounds[ai + 1] + 0.85)
		var span_len: float = absf(z_b - z_a)
		var max_rise: float = 3.25
		for si_c in range(21):
			var tc: float = float(si_c) / 20.0
			var sc: float = sin(tc * PI)
			if sc > 0.05:
				var zc_chk: float = z_a - tc * span_len
				var deck_bot_c: float = _bridge_deck_y(zc_chk) - 0.48
				max_rise = minf(max_rise, (deck_bot_c - 0.08 - 0.28 - 5.35) / sc)
		var arch_segs: int = 11
		for vi in range(arch_segs):
			var t0: float = float(vi) / float(arch_segs)
			var t1: float = float(vi + 1) / float(arch_segs)
			var z0: float = z_a - t0 * span_len
			var y0: float = 5.35 + max_rise * sin(t0 * PI)
			var dy0: float = max_rise * PI * cos(t0 * PI)
			var nl0: float = sqrt(span_len * span_len + dy0 * dy0)
			var ny0: float = span_len / nl0
			var nz0: float = dy0 / nl0
			var z0_bot: float = z0 - 0.28 * nz0
			var y0_bot: float = y0 - 0.28 * ny0
			var z0_top: float = z0 + 0.28 * nz0
			var y0_top: float = y0 + 0.28 * ny0

			var z1: float = z_a - t1 * span_len
			var y1: float = 5.35 + max_rise * sin(t1 * PI)
			var dy1: float = max_rise * PI * cos(t1 * PI)
			var nl1: float = sqrt(span_len * span_len + dy1 * dy1)
			var ny1: float = span_len / nl1
			var nz1: float = dy1 / nl1
			var z1_bot: float = z1 - 0.28 * nz1
			var y1_bot: float = y1 - 0.28 * ny1
			var z1_top: float = z1 + 0.28 * nz1
			var y1_top: float = y1 + 0.28 * ny1

			for sgn: float in [-1.0, 1.0]:
				var x0: float = sgn * 3.68 - 0.32
				var x1: float = sgn * 3.68 + 0.32
				var pts: Array[Vector3] = [
					Vector3(x0, y1_bot, z1_bot),
					Vector3(x1, y1_bot, z1_bot),
					Vector3(x1, y1_top, z1_top),
					Vector3(x0, y1_top, z1_top),
					Vector3(x0, y0_bot, z0_bot),
					Vector3(x1, y0_bot, z0_bot),
					Vector3(x1, y0_top, z0_top),
					Vector3(x0, y0_top, z0_top),
				]
				_build_convex_8pt_prism(
					g, "BridgeArch_Rib_%d_%d_%d" % [ai, vi, int(sgn)],
					pts, "curb_stone", 2.4, Color(0.95, 0.92, 0.87), LAYER_SOLID, true
				)

	# 4. Bridgehead Stone Guardhouse Gateposts at z = -154.5m (grounded cleanly on mainland)
	for sgn_g: float in [-1.0, 1.0]:
		var gtag: String = "W" if sgn_g < 0.0 else "E"
		var gx: float = sgn_g * 4.95
		var gz: float = -154.50
		_mats.add_solid_prop_box(g, "BridgeheadPlinth_%s" % gtag, Vector3(gx, BASE_Y + 0.24, gz), Vector3(1.66, 0.56, 1.66), Vector3.ZERO, "curb_stone", 2.4, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_prop_box(g, "BridgeheadPillar_%s" % gtag, Vector3(gx, BASE_Y + 2.35, gz), Vector3(1.42, 3.68, 1.42), Vector3.ZERO, "stone_foundation", 3.0, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_prop_box(g, "BridgeheadCornice_%s" % gtag, Vector3(gx, BASE_Y + 4.30, gz), Vector3(1.68, 0.28, 1.68), Vector3.ZERO, "curb_stone", 2.4, Color(0.98, 0.95, 0.90), LAYER_SOLID, true)
		var c_t: int = g.get_child_count()
		R27Props3D.add_3d_conical_turret(g, _mats, "BridgeheadCap_%s" % gtag, Vector3(gx, BASE_Y + 4.44, gz), Vector3(0.68, 0.55, 0.68), 22.5, "roof_terracotta", Color(1.0, 0.94, 0.88))
		for ci in range(c_t, g.get_child_count()):
			_rename_child_meshes_prefix(g.get_child(ci), "Roof_")
		var c_l2: int = g.get_child_count()
		R27Props3D.add_3d_lantern(g, _mats, "BridgeheadLantern_%s" % gtag, Vector3(gx - sgn_g * 0.92, BASE_Y + 3.15, gz), 0.44, 0.54, 1.55, true)
		for ci in range(c_l2, g.get_child_count()):
			_rename_child_meshes_prefix(g.get_child(ci), "Lantern_")
		var c_b2: int = g.get_child_count()
		R30Kit.add_pennant_banner(g, _mats, "BridgeheadBanner_%s" % gtag, Vector3(gx, BASE_Y + 2.35, gz + 0.82), 0.72, 1.50, 0.0, "crimson_gold", true)
		for ci in range(c_b2, g.get_child_count()):
			_rename_child_meshes_prefix(g.get_child(ci), "Banner_")
		_record_audit("bridgehead_post_" + gtag.to_lower(), "prop", Vector3(gx, BASE_Y, gz), Vector3(1.66, 4.6, 1.66), BASE_Y, g)

	var mid_br_y: float = _bridge_deck_y(-123.50)
	_record_audit("bridge_north_sea_grand", "landmark", Vector3(0.0, mid_br_y, -123.50), Vector3(BRIDGE_WIDTH, 1.6, total_len), mid_br_y, g)


# ---------------------------------------------------------------------------
# B. Grounded North Outskirts Mainland Plateaus & Coastline (0 ZF2!)
# ---------------------------------------------------------------------------
func _build_mainland_plateaus_and_coast() -> void:
	var g: Node3D = _make_group("Outskirts_MainlandGround")

	# 1. Central 6.4m Cobble Highway & Ruins Forecourt Plaza (Y = 9.025m) + North Bridgehead Abutment (100% disjoint!)
	_add_grounded_box(g, "Outskirts_Highway_Road", -3.20, 3.20, -223.80, -153.84, BASE_Y - 0.55, BASE_Y + 0.025, "cobble_street", 3.8, Color(1.01, 0.99, 0.96), LAYER_WALKABLE)
	_add_grounded_box(g, "BridgeNorthAbutment_RoadUnder", -3.20, 3.20, -155.50, -153.50, -3.74, BASE_Y - 0.60, "stone_foundation", 3.6, Color(0.92, 0.90, 0.86), LAYER_SOLID)
	_add_grounded_box(g, "BridgeNorthAbutment_Core", -4.26, 4.26, -153.46, -152.50, -3.74, BASE_Y - 0.60, "stone_foundation", 3.6, Color(0.92, 0.90, 0.86), LAYER_SOLID)
	for sgn_w: float in [-1.0, 1.0]:
		var wtag: String = "W" if sgn_w < 0.0 else "E"
		var wx0: float = -7.20 if sgn_w < 0.0 else 4.32
		var wx1: float = -4.32 if sgn_w < 0.0 else 7.20
		_add_grounded_box(g, "BridgeNorthWing_%s" % wtag, wx0, wx1, -153.46, -152.50, -3.74, 8.92, "stone_foundation", 3.6, Color(0.92, 0.90, 0.86), LAYER_SOLID)
		_add_grounded_box(g, "BridgeNorthWingCope_%s" % wtag, wx0, wx1, -153.46, -152.46, 8.92, 9.08, "curb_stone", 2.8, Color(0.98, 0.95, 0.90), LAYER_SOLID)
	_add_grounded_box(g, "Outskirts_RuinsFootApron_Plaza", -12.00, 12.00, -235.96, -223.84, SEABED_Y, BASE_Y + 0.025, "plaza_flagstone", 3.8, Color(1.03, 1.00, 0.95), LAYER_WALKABLE)

	# 2. West Base Meadow & Trail to Ruins (Y = 9.000m, clear of Wheat T1 x <= -37.0)
	_add_grounded_box(g, "Outskirts_WestBase_Ground", -88.00, -3.24, -183.96, -153.50, SEABED_Y, BASE_Y, "grass_terrace_wheat", 4.4, Color(0.98, 1.02, 0.94), LAYER_WALKABLE)
	_add_grounded_box(g, "Outskirts_WestTrailN_Ground", -36.96, -3.24, -223.80, -184.00, SEABED_Y, BASE_Y, "grass_terrace_wheat", 4.4, Color(0.98, 1.02, 0.94), LAYER_WALKABLE)
	_add_grounded_box(g, "Outskirts_WestTrailRuin_Ground", -36.96, -12.04, -235.96, -223.84, SEABED_Y, BASE_Y, "grass_terrace_wheat", 4.4, Color(0.98, 1.02, 0.94), LAYER_WALKABLE)

	# 3. Tier 1 & Tier 2 Wheat Terraces + Western Shoulder + Lush NW Ridge
	_add_grounded_box(g, "Outskirts_WheatT1_South_Ground", -86.00, -37.00, -215.96, -184.00, SEABED_Y, WHEAT_T1_Y, "grass_terrace_wheat", 4.4, Color(1.00, 1.03, 0.92), LAYER_WALKABLE)
	_add_grounded_box(g, "Outskirts_WheatT1_NE_Ground", -50.96, -37.00, -248.00, -216.00, SEABED_Y, WHEAT_T1_Y, "grass_terrace_wheat", 4.4, Color(1.00, 1.03, 0.92), LAYER_WALKABLE)
	_add_grounded_box(g, "Outskirts_WheatT2_Ground", -86.00, -51.00, -248.00, -216.00, SEABED_Y, WHEAT_T2_Y, "grass_terrace_wheat", 4.4, Color(1.02, 1.04, 0.90), LAYER_WALKABLE)
	_add_grounded_box(g, "Outskirts_WestShoulder_Ground", -88.00, -86.04, -248.00, -184.00, SEABED_Y, BASE_Y, "cliff_rock_strata", 4.8, Color(0.84, 0.86, 0.85), LAYER_WALKABLE)
	_add_grounded_box(g, "Outskirts_NW_Ridge_Ground", -88.00, -34.04, -290.00, -248.04, SEABED_Y, 12.60, "grass_terrace_wheat", 4.8, Color(0.95, 1.00, 0.90), LAYER_WALKABLE)

	# 4. East Woods Banks & Carved Brook Channel (z = -246..-153.5)
	_build_east_brook_and_bank_slabs(g)

	# 5. NE Brook Spring Ridge & Vista Overlook Plateau
	_add_grounded_box(g, "Outskirts_BrookSpring_Ground", 34.04, 88.00, -290.00, -246.04, SEABED_Y, 11.60, "grass_terrace_wheat", 4.8, Color(0.94, 0.99, 0.90), LAYER_WALKABLE)
	_add_grounded_box(g, "Outskirts_VistaOverlook_Plaza", 53.80, 64.50, -163.50, -153.50, SEABED_Y, VISTA_Y, "plaza_flagstone", 3.6, Color(1.03, 1.00, 0.95), LAYER_WALKABLE)

	# 6. Zone 4 Ancient Ruins Courtyard + Grass Wings
	_add_grounded_box(g, "Outskirts_RuinsCourtyard_Plaza", -24.00, 24.00, -268.00, -236.00, SEABED_Y, RUINS_Y, "plaza_flagstone", 4.0, Color(1.01, 0.99, 0.94), LAYER_WALKABLE)
	_add_grounded_box(g, "Outskirts_RuinsWingW_Ground", -34.00, -24.04, -276.00, -236.00, SEABED_Y, RUINS_Y, "grass_terrace_wheat", 4.4, Color(0.96, 1.00, 0.92), LAYER_WALKABLE)
	_add_grounded_box(g, "Outskirts_RuinsWingE_Ground", 24.04, 34.00, -276.00, -236.00, SEABED_Y, RUINS_Y, "grass_terrace_wheat", 4.4, Color(0.96, 1.00, 0.92), LAYER_WALKABLE)
	_add_grounded_box(g, "Outskirts_RuinsNorth_Ground", -24.00, 24.00, -276.00, -268.04, SEABED_Y, RUINS_Y, "grass_terrace_wheat", 4.4, Color(0.96, 1.00, 0.92), LAYER_WALKABLE)

	# 7. Zone 5 North Pass Plateau + Short Connecting Ramp
	_add_sloped_z_slab(
		g, "Outskirts_NorthPass_Ramp",
		-4.40, 4.40, -276.04, -279.00, RUINS_Y, PASS_Y, 10.60, 10.60,
		"cobble_street", 3.6, Color(1.01, 0.99, 0.95), LAYER_WALKABLE
	)
	_add_grounded_box(g, "Outskirts_NorthPassPath_Road", -4.40, 4.40, -290.00, -279.04, SEABED_Y, PASS_Y, "cobble_street", 3.6, Color(1.01, 0.99, 0.95), LAYER_WALKABLE)
	_add_grounded_box(g, "Outskirts_NorthPassWingW_Ground", -34.00, -4.44, -290.00, -276.04, SEABED_Y, PASS_Y, "dirt_path_moss", 4.2, Color(0.94, 0.92, 0.88), LAYER_WALKABLE)
	_add_grounded_box(g, "Outskirts_NorthPassWingE_Ground", 4.44, 34.00, -290.00, -276.04, SEABED_Y, PASS_Y, "dirt_path_moss", 4.2, Color(0.94, 0.92, 0.88), LAYER_WALKABLE)

	# 8. Coastal Sea-Cliff Masonry/Strata Apron & Sea Boulder Outcrops along z = -153.5m (y_bot >= -3.74 -> 0 ZF2 w/ seabed)
	for c_spec: Array in [
		[-88.0, -7.26, "W"],
		[7.26, 47.6, "ME"],
		[64.6, 88.0, "E"],
	]:
		_add_grounded_box(
			g, "Outskirts_CoastalMainlandCliff_%s" % str(c_spec[2]),
			float(c_spec[0]), float(c_spec[1]), -153.46, -152.96, -3.74, 8.92,
			"cliff_rock_strata", 4.8, Color(0.84, 0.86, 0.84), LAYER_SOLID
		)
		_add_grounded_box(
			g, "Outskirts_CoastalCliffLedge_%s" % str(c_spec[2]),
			float(c_spec[0]), float(c_spec[1]), -152.92, -151.70, -3.70, 3.10,
			"cliff_rock_strata", 4.8, Color(0.76, 0.79, 0.80), LAYER_SOLID
		)
	var sea_boulders: Array[Array] = [
		[-78.0, -150.5, Vector3(1.6, 1.4, 1.5), 22.0, true],
		[-60.0, -150.6, Vector3(1.4, 1.2, 1.3), -34.0, false],
		[-42.0, -150.4, Vector3(1.8, 1.5, 1.6), 48.0, true],
		[-24.0, -150.6, Vector3(1.5, 1.3, 1.4), -15.0, false],
		[-11.5, -150.4, Vector3(1.3, 1.2, 1.3), 65.0, true],
		[ 12.0, -150.5, Vector3(1.4, 1.2, 1.3), -42.0, true],
		[ 28.0, -150.6, Vector3(1.7, 1.4, 1.5), 18.0, false],
		[ 41.5, -150.4, Vector3(1.5, 1.3, 1.4), -68.0, true],
		[ 69.5, -150.5, Vector3(1.6, 1.4, 1.5), 35.0, true],
		[ 82.0, -150.6, Vector3(1.8, 1.6, 1.6), -25.0, false],
	]
	for sbi in range(sea_boulders.size()):
		var sb_d: Array = sea_boulders[sbi]
		var bx: float = float(sb_d[0])
		var bz: float = float(sb_d[1])
		_add_grounded_box(
			g, "CoastSeaBoulderPedestal_%d" % sbi,
			bx - 0.90, bx + 0.90, bz - 0.90, bz + 0.90, SEABED_Y - 0.24, WATER_Y + 0.05,
			"water_stone_moss", 3.2, Color(0.50, 0.56, 0.56), LAYER_SOLID
		)
		_add_outskirts_boulder(
			g, "CoastSeaBoulder_%d" % sbi,
			Vector3(bx, WATER_Y - 0.15, bz),
			sb_d[2] as Vector3, float(sb_d[3]), bool(sb_d[4]), WATER_Y + 0.8, WATER_Y
		)

	# 9. Highway Milestone Signpost & Roadside Curbs/Lanterns
	_build_highway_details(g)


func _build_east_brook_and_bank_slabs(parent: Node3D) -> void:
	# Exact disjoint Z strips matching brook_cx(z) with >= 0.04m XZ clearance on all seams
	var z_strips: Array[Array] = [
		[-153.50, -163.50,  3.24, 64.54, true],
		[-163.54, -166.00,  3.24, -999.0, false],
		[-166.04, -173.00,  3.24, -999.0, false],
		[-173.04, -180.00,  3.24, -999.0, false],
		[-180.04, -183.96,  3.24, -999.0, false],
		[-184.00, -223.80,  3.24, -999.0, false],
		[-223.84, -235.96, 12.04, -999.0, false],
		[-236.00, -246.00, 34.04, -999.0, false],
	]
	for si in range(z_strips.size()):
		var zs: Array = z_strips[si]
		var z_s: float = float(zs[0])
		var z_n: float = float(zs[1])
		var x_min_w: float = float(zs[2])
		var east_start_override: float = float(zs[3])
		var skip_vista: bool = bool(zs[4])

		var cx_s: float = _brook_cx(z_s)
		var cx_n: float = _brook_cx(z_n)
		var wb_x1_s: float = cx_s - 2.30
		var wb_x1_n: float = cx_n - 2.30

		# West Bank slab
		var wb_pts: Array[Vector3] = [
			Vector3(x_min_w, SEABED_Y, z_n), Vector3(wb_x1_n, SEABED_Y, z_n),
			Vector3(wb_x1_n, BASE_Y, z_n), Vector3(x_min_w, BASE_Y, z_n),
			Vector3(x_min_w, SEABED_Y, z_s), Vector3(wb_x1_s, SEABED_Y, z_s),
			Vector3(wb_x1_s, BASE_Y, z_s), Vector3(x_min_w, BASE_Y, z_s),
		]
		_build_convex_8pt_prism(parent, "Outskirts_EastWestBank_Ground_%d" % si, wb_pts, "grass_terrace_wheat", 4.4, Color(0.98, 1.02, 0.94), LAYER_WALKABLE, true)

		# Brook Bed slab (bottom -4.15m != -4.25m and 0.04m XZ gap -> 0 ZF2)
		var bb_pts: Array[Vector3] = [
			Vector3(cx_n - 2.26, -4.15, z_n), Vector3(cx_n + 2.26, -4.15, z_n),
			Vector3(cx_n + 2.26, BROOK_BED_Y, z_n), Vector3(cx_n - 2.26, BROOK_BED_Y, z_n),
			Vector3(cx_s - 2.26, -4.15, z_s), Vector3(cx_s + 2.26, -4.15, z_s),
			Vector3(cx_s + 2.26, BROOK_BED_Y, z_s), Vector3(cx_s - 2.26, BROOK_BED_Y, z_s),
		]
		_build_convex_8pt_prism(parent, "Outskirts_BrookBed_Ground_%d" % si, bb_pts, "water_stone_moss", 3.6, Color(0.55, 0.64, 0.62), LAYER_WALKABLE, true)

		# East Bank slab (splits cleanly around VistaOverlook x in [53.80, 64.50] for z in [-163.5, -153.5])
		var eb_x0_s: float = east_start_override if skip_vista else (cx_s + 2.30)
		var eb_x0_n: float = east_start_override if skip_vista else (cx_n + 2.30)
		var eb_pts: Array[Vector3] = [
			Vector3(eb_x0_n, SEABED_Y, z_n), Vector3(88.00, SEABED_Y, z_n),
			Vector3(88.00, BASE_Y, z_n), Vector3(eb_x0_n, BASE_Y, z_n),
			Vector3(eb_x0_s, SEABED_Y, z_s), Vector3(88.00, SEABED_Y, z_s),
			Vector3(88.00, BASE_Y, z_s), Vector3(eb_x0_s, BASE_Y, z_s),
		]
		_build_convex_8pt_prism(parent, "Outskirts_EastEastBank_Ground_%d" % si, eb_pts, "grass_terrace_wheat", 4.4, Color(0.98, 1.02, 0.94), LAYER_WALKABLE, true)

		if skip_vista:
			# Narrow coastal green margin between brook east bank (52.30) and vista west cliff (53.76)
			_add_grounded_box(parent, "Outskirts_VistaWestLip_Ground", 52.30, 53.76, -163.50, -153.50, SEABED_Y, BASE_Y, "water_stone_moss", 3.6, Color(0.76, 0.82, 0.78), LAYER_WALKABLE)


func _build_highway_details(parent: Node3D) -> void:
	# Continuous road curbstones along the full cobble highway (z = -154.5..-222.5), leaving clean cross-path openings
	var curb_spans: Array[Array] = [
		[-3.44, -154.5, -164.5],
		[-3.44, -173.5, -196.0],
		[-3.44, -204.0, -222.5],
		[ 3.44, -154.5, -165.0],
		[ 3.44, -176.5, -193.0],
		[ 3.44, -199.0, -222.5],
	]
	for ci in range(curb_spans.size()):
		var cs: Array = curb_spans[ci]
		var cx: float = float(cs[0])
		var z0: float = float(cs[1])
		var z1: float = float(cs[2])
		_mats.add_solid_prop_box(
			parent, "HighwayCurb_%d" % ci,
			Vector3(cx, BASE_Y + 0.075, (z0 + z1) * 0.5), Vector3(0.24, 0.15, absf(z1 - z0)),
			Vector3.ZERO, "curb_stone", 2.4, Color(0.96, 0.94, 0.90), LAYER_SOLID, true
		)

	# Roadside lanterns
	_add_outskirts_lantern_post(parent, "OutskirtsLamp_SW", Vector3(-4.10, BASE_Y, -166.0), 90.0, false, 1.4, 11.0, 0.4)
	_add_outskirts_lantern_post(parent, "OutskirtsLamp_SE", Vector3( 4.10, BASE_Y, -166.0), -90.0, true, 1.45, 12.5, 0.9)
	_add_outskirts_lantern_post(parent, "OutskirtsLamp_MW", Vector3(-4.10, BASE_Y, -186.5), 90.0, true, 1.45, 12.5, 1.5)
	_add_outskirts_lantern_post(parent, "OutskirtsLamp_ME", Vector3( 4.10, BASE_Y, -186.5), -90.0, false, 1.4, 11.0, 2.1)
	_add_outskirts_lantern_post(parent, "OutskirtsLamp_NW", Vector3(-4.10, BASE_Y, -210.0), 90.0, false, 1.4, 11.0, 2.7)
	_add_outskirts_lantern_post(parent, "OutskirtsLamp_NE", Vector3( 4.10, BASE_Y, -210.0), -90.0, false, 1.4, 11.0, 3.2)

	# Wooden directional milestone signpost
	var ms_pos: Vector3 = Vector3(4.35, BASE_Y, -161.5)
	var ms: Node3D = Node3D.new()
	ms.name = "OutskirtsMilestoneSign"
	ms.position = ms_pos
	parent.add_child(ms)
	_mats.add_solid_cylinder(ms, "SignPost", Vector3(0.0, -0.04, 0.0), 0.12, 2.48, "timber_beam_dark", 8, 1.8, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(ms, "SignArmE", Vector3(0.55, 2.10, 0.0), Vector3(1.10, 0.28, 0.10), Vector3(0.0, -14.0, 0.0), "wood_oak_furniture", 1.2, Color(0.98, 0.90, 0.74), LAYER_SOLID, true)
	_mats.add_solid_prop_box(ms, "SignArmW", Vector3(-0.55, 1.72, 0.0), Vector3(1.10, 0.28, 0.10), Vector3(0.0, 12.0, 0.0), "wood_oak_furniture", 1.2, Color(0.95, 0.87, 0.71), LAYER_SOLID, true)
	_record_audit("outskirts_milestone_sign", "prop", ms_pos, Vector3(1.4, 2.5, 0.4), BASE_Y, ms)


# ---------------------------------------------------------------------------
# C1. Zone 1 — Bridgehead Caravan Waystation (x=-30..+30, z=-153.5..-192)
# ---------------------------------------------------------------------------
func _build_zone1_caravan_waystation() -> void:
	var g: Node3D = _make_group("Zone1_CaravanWaystation")

	# East Caravan Camp: covered merchant wagon + 2 tents + campfire + benches + crates
	_build_merchant_wagon(g, Vector3(20.5, BASE_Y, -173.5), -28.0)
	_build_canvas_tent(g, "CaravanTent_N", Vector3(14.5, BASE_Y, -166.5), 35.0, "awning_red_cream")
	_build_canvas_tent(g, "CaravanTent_S", Vector3(23.5, BASE_Y, -179.0), -145.0, "awning_teal_gold")
	_build_campfire_ring(g, Vector3(16.8, BASE_Y, -174.2))

	# Log benches & cargo barrels around camp
	_build_log_bench(g, "CampBench_W", Vector3(14.6, BASE_Y, -174.2), 92.0)
	_build_log_bench(g, "CampBench_S", Vector3(16.9, BASE_Y, -176.4), 6.0)
	_add_barrel(g, "CampBarrel_1", Vector3(18.5, BASE_Y, -169.8), 1.0, 12.0)
	_add_barrel(g, "CampBarrel_2", Vector3(19.4, BASE_Y, -170.3), 0.92, -25.0)
	_mats.add_solid_prop_box(g, "CampCrates_1", Vector3(17.9, BASE_Y + 0.34, -171.2), Vector3(0.76, 0.68, 0.76), Vector3(0.0, 18.0, 0.0), "market_fruit_crates", 1.2, Color.WHITE, LAYER_SOLID, true)
	_record_audit("camp_crates_1", "prop", Vector3(17.9, BASE_Y, -171.2), Vector3(0.76, 0.68, 0.76), BASE_Y, g)

	# West Wayfarer Rest: roadside timber shelter, notice board, hay bales, hand-cart
	_build_wayfarer_shelter(g, Vector3(-18.5, BASE_Y, -169.5), 18.0)
	_build_notice_board(g, Vector3(-13.5, BASE_Y, -165.5), 25.0)
	_add_hay_bale(g, "WestHayBale_1", Vector3(-22.2, BASE_Y, -173.4), 14.0)
	_add_hay_bale(g, "WestHayBale_2", Vector3(-21.1, BASE_Y, -174.2), -22.0)
	_build_hand_cart(g, Vector3(-15.5, BASE_Y, -175.6), -36.0)


func _build_merchant_wagon(parent: Node3D, pos: Vector3, yaw_deg: float) -> void:
	var w: Node3D = Node3D.new()
	w.name = "CaravanMerchantWagon"
	w.position = pos
	w.rotation_degrees.y = yaw_deg
	parent.add_child(w)

	# 4 Spoked Oak Wheels grounded cleanly at local y = 0 (center y = 0.56)
	for wx: float in [-1.14, 1.14]:
		for wz: float in [-1.15, 1.15]:
			var wh_holder: Node3D = Node3D.new()
			wh_holder.name = "Wheel_%d_%d" % [int(wx * 10.0), int(wz * 10.0)]
			wh_holder.position = Vector3(wx, 0.56, wz)
			wh_holder.rotation_degrees.z = 90.0
			w.add_child(wh_holder)
			_mats.add_solid_cylinder(wh_holder, "Rim", Vector3(0.0, -0.09, 0.0), 0.56, 0.18, "timber_beam_dark", 12, 1.4, Color.WHITE, LAYER_SOLID, true)
			_mats.add_solid_cylinder(wh_holder, "Hub", Vector3(0.0, -0.13, 0.0), 0.18, 0.26, "wood_oak_furniture", 8, 1.0, Color(0.95, 0.85, 0.70), LAYER_SOLID, true)

	# Axles, undercarriage cargo crate, timber wagon bed, slatted side rails & driver seat
	_mats.add_solid_prop_box(w, "WagonAxleF", Vector3(0.0, 0.56,  1.15), Vector3(2.26, 0.16, 0.18), Vector3.ZERO, "timber_beam_dark", 1.8, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(w, "WagonAxleB", Vector3(0.0, 0.56, -1.15), Vector3(2.26, 0.16, 0.18), Vector3.ZERO, "timber_beam_dark", 1.8, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(w, "WagonUndercarriageCrate", Vector3(0.0, 0.30, 0.0), Vector3(1.10, 0.60, 1.50), Vector3.ZERO, "market_fruit_crates", 1.4, Color(0.92, 0.86, 0.78), LAYER_SOLID, true)
	_mats.add_solid_prop_box(w, "WagonBed", Vector3(0.0, 0.76, 0.0), Vector3(2.08, 0.22, 3.60), Vector3.ZERO, "wood_planks_oak", 2.2, Color(0.90, 0.78, 0.62), LAYER_SOLID, true)
	for sx: float in [-0.98, 0.98]:
		_mats.add_solid_prop_box(w, "WagonSideRail_%.0f" % sx, Vector3(sx, 1.24, -0.10), Vector3(0.12, 0.72, 3.20), Vector3.ZERO, "wood_oak_furniture", 2.0, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(w, "WagonSeat", Vector3(0.0, 1.12, 1.48), Vector3(1.88, 0.22, 0.52), Vector3.ZERO, "wood_oak_furniture", 1.8, Color.WHITE, LAYER_SOLID, true)

	# Curved canvas wagon hood (segmented arch canopy + cargo sacks)
	var arch_segs: int = 6
	for ai in range(arch_segs):
		var t: float = (float(ai) + 0.5) / float(arch_segs)
		var ang: float = lerpf(-0.42 * PI, 0.42 * PI, t)
		var hx: float = sin(ang) * 1.06
		var hy: float = 1.62 + cos(ang) * 1.12
		var roll: float = -rad_to_deg(ang)
		_mats.add_solid_prop_box(
			w, "WagonCanopy_%d" % ai, Vector3(hx, hy, -0.25), Vector3(0.56, 0.12, 2.86),
			Vector3(0.0, 0.0, roll), "sail_cloth_cream", 2.0, Color(1.02, 0.98, 0.90), LAYER_SOLID, true
		)
	_mats.add_solid_prop_box(w, "WagonCargoCrate", Vector3(-0.32, 1.18, -0.45), Vector3(0.76, 0.60, 0.84), Vector3.ZERO, "market_fruit_crates", 1.2, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(w, "WagonCargoSack", Vector3(0.42, 1.12, -0.25), Vector3(0.62, 0.48, 0.72), Vector3(0.0, 15.0, 0.0), "sail_cloth_cream", 1.2, Color(0.95, 0.90, 0.80), LAYER_SOLID, true)

	var wl: OmniLight3D = OmniLight3D.new()
	wl.name = "WagonLanternLight"
	wl.position = Vector3(0.0, 2.35, 1.60)
	wl.light_color = Color("#FFCA7A")
	wl.light_energy = 1.35
	wl.omni_range = 10.5
	wl.shadow_enabled = false
	w.add_child(wl)
	_register_light(wl, true, 0.06, 0.7)
	var c_wl: int = w.get_child_count()
	R27Props3D.add_3d_lantern(w, _mats, "WagonFrontLantern", Vector3(0.0, 2.05, 1.56), 0.36, 0.44, 1.4, true)
	for ci in range(c_wl, w.get_child_count()):
		_rename_child_meshes_prefix(w.get_child(ci), "Lantern_")

	_record_audit("caravan_merchant_wagon", "prop", pos, Vector3(2.4, 2.8, 3.8), pos.y, w)


func _build_canvas_tent(parent: Node3D, tname: String, pos: Vector3, yaw_deg: float, awning_tex: String) -> void:
	var t: Node3D = Node3D.new()
	t.name = tname
	t.position = pos
	t.rotation_degrees.y = yaw_deg
	parent.add_child(t)

	for px: float in [-1.55, 1.55]:
		for pz: float in [-1.80, 1.80]:
			_mats.add_solid_cylinder(t, "CornerPost_%.1f_%.1f" % [px, pz], Vector3(px, -0.04, pz), 0.08, 1.65, "timber_beam_dark", 8, 1.6, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_cylinder(t, "RidgePoleF", Vector3(0.0, -0.04,  1.86), 0.09, 2.55, "timber_beam_dark", 8, 1.6, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_cylinder(t, "RidgePoleB", Vector3(0.0, -0.04, -1.86), 0.09, 2.55, "timber_beam_dark", 8, 1.6, Color.WHITE, LAYER_SOLID, true)
	_mats.add_sloped_roof(t, tname + "_RoofCanopy", Vector3(0.0, 1.55, 0.0), 3.45, 3.95, 1.05, 0.0, awning_tex, 2.2, Color.WHITE, false, true, awning_tex, true)
	_mats.add_solid_prop_box(t, "TentBedroll", Vector3(-0.55, 0.045, -0.35), Vector3(1.10, 0.04, 1.75), Vector3.ZERO, "bed_quilt_plaid", 1.4, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(t, "TentSupplyBox", Vector3(0.75, 0.28, -0.60), Vector3(0.72, 0.60, 0.72), Vector3(0.0, 12.0, 0.0), "market_fruit_crates", 1.2, Color.WHITE, LAYER_SOLID, true)
	var supply_world: Vector3 = pos + (Basis(Vector3.UP, deg_to_rad(yaw_deg)) * Vector3(0.75, 0.0, -0.60))
	_record_audit(tname.to_lower(), "prop", supply_world, Vector3(0.72, 0.60, 0.72), pos.y, t)


func _build_campfire_ring(parent: Node3D, pos: Vector3) -> void:
	var cf: Node3D = Node3D.new()
	cf.name = "CaravanCampfire"
	cf.position = pos
	parent.add_child(cf)

	for si in range(8):
		var a: float = float(si) * TAU / 8.0
		var sp: Vector3 = Vector3(cos(a) * 0.74, 0.14, sin(a) * 0.74)
		_mats.add_solid_prop_box(cf, "StoneRing_%d" % si, sp, Vector3(0.36, 0.32, 0.34), Vector3(0.0, -rad_to_deg(a), 0.0), "curb_stone", 1.4, Color(0.78, 0.76, 0.74), LAYER_SOLID, true)
	var log_ys: Array[float] = [0.15, 0.21, 0.27]
	for li in range(3):
		var la: float = float(li) * 60.0 + 18.0
		_mats.add_solid_prop_box(cf, "CharredLog_%d" % li, Vector3(0.0, log_ys[li], 0.0), Vector3(0.96, 0.18, 0.18), Vector3(8.0, la, 0.0), "timber_beam_dark", 1.2, Color(0.55, 0.42, 0.34), LAYER_SOLID, true)

	var ember_mat: ShaderMaterial = _mats.get_world_mat("hearth_brick_stone", Vector2.ONE, Color(1.45, 0.62, 0.18), false, false, 1.85, Color(1.0, 0.46, 0.12))
	var flame_mat: ShaderMaterial = _mats.get_world_mat("plaster_warm_ochre", Vector2.ONE, Color(1.55, 1.05, 0.32), false, false, 2.60, Color(1.0, 0.66, 0.18))
	var ember: MeshInstance3D = MeshInstance3D.new()
	ember.name = "CampfireEmbers"
	ember.mesh = _mats._build_uv_box_mesh(Vector3(0.52, 0.18, 0.52), 0.6, 0.6, ember_mat)
	ember.position = Vector3(0.0, 0.12, 0.0)
	ember.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cf.add_child(ember)
	_mats.mark_no_batch(ember)

	for fi in range(3):
		var fmi: MeshInstance3D = MeshInstance3D.new()
		fmi.name = "CampfireFlame_%d" % fi
		fmi.mesh = _mats._build_uv_box_mesh(Vector3(0.22, 0.38, 0.22), 0.5, 0.5, flame_mat)
		var bpos: Vector3 = Vector3((float(fi) - 1.0) * 0.14, 0.38, (0.10 if fi == 1 else -0.06))
		fmi.position = bpos
		fmi.rotation_degrees = Vector3(12.0 * float(fi - 1), float(fi) * 42.0, 0.0)
		fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cf.add_child(fmi)
		_mats.mark_no_batch(fmi)
		_flame_plumes.append({"node": fmi, "base_pos": bpos, "phase": float(fi) * 1.9})

	var fl: OmniLight3D = OmniLight3D.new()
	fl.name = "CampfireLight"
	fl.position = Vector3(0.0, 0.95, 0.0)
	fl.light_color = Color("#FFA850")
	fl.light_energy = 1.90
	fl.omni_range = 11.5
	fl.omni_attenuation = 1.20
	fl.shadow_enabled = false
	cf.add_child(fl)
	_register_light(fl, true, 0.16, 0.3)
	_record_audit("caravan_campfire", "prop", pos, Vector3(1.6, 0.5, 1.6), pos.y, cf)


func _build_log_bench(parent: Node3D, bname: String, pos: Vector3, yaw_deg: float) -> void:
	var b: Node3D = Node3D.new()
	b.name = bname
	b.position = pos
	b.rotation_degrees.y = yaw_deg
	parent.add_child(b)
	_mats.add_solid_prop_box(b, "LogSeat", Vector3(0.0, 0.36, 0.0), Vector3(1.90, 0.34, 0.48), Vector3.ZERO, "timber_beam_dark", 1.8, Color(0.86, 0.72, 0.58), LAYER_SOLID, true)
	for lx: float in [-0.72, 0.72]:
		_mats.add_solid_prop_box(b, "LogFoot_%.1f" % lx, Vector3(lx, 0.10, 0.0), Vector3(0.28, 0.24, 0.52), Vector3.ZERO, "stone_foundation", 1.4, Color.WHITE, LAYER_SOLID, true)
	_record_audit(bname.to_lower(), "prop", pos, Vector3(1.9, 0.5, 0.5), pos.y, b)


func _add_barrel(parent: Node3D, bname: String, pos: Vector3, sc: float, yaw_deg: float) -> void:
	var g: Node3D = Node3D.new()
	g.name = bname
	g.position = pos
	g.rotation_degrees.y = yaw_deg
	g.scale = Vector3.ONE * sc
	parent.add_child(g)
	_mats.add_solid_cylinder(g, "Staves", Vector3(0.0, -0.02, 0.0), 0.38, 0.96, "wood_oak_furniture", 10, 1.5, Color(0.90, 0.78, 0.64), LAYER_SOLID, true)
	for hy: float in [0.18, 0.78]:
		_mats.add_solid_cylinder(g, "Hoop_%.2f" % hy, Vector3(0.0, hy, 0.0), 0.425, 0.08, "curb_stone", 10, 1.0, Color(0.24, 0.26, 0.30), LAYER_SOLID, true)
	_record_audit(bname.to_lower(), "prop", pos, Vector3(0.85 * sc, 0.96 * sc, 0.85 * sc), pos.y, g)


func _build_wayfarer_shelter(parent: Node3D, pos: Vector3, yaw_deg: float) -> void:
	var s: Node3D = Node3D.new()
	s.name = "WayfarerRoadsideShelter"
	s.position = pos
	s.rotation_degrees.y = yaw_deg
	parent.add_child(s)

	for px: float in [-1.85, 1.85]:
		for pz: float in [-1.45, 1.45]:
			_mats.add_solid_prop_box(s, "PostPlinth_%.1f_%.1f" % [px, pz], Vector3(px, 0.16, pz), Vector3(0.42, 0.36, 0.42), Vector3.ZERO, "curb_stone", 1.4, Color.WHITE, LAYER_SOLID, true)
			_mats.add_solid_prop_box(s, "Post_%.1f_%.1f" % [px, pz], Vector3(px, 1.48, pz), Vector3(0.24, 2.36, 0.24), Vector3.ZERO, "timber_beam_dark", 1.8, Color.WHITE, LAYER_SOLID, true)
	_mats.add_sloped_roof(s, "ShelterRoof", Vector3(0.0, 2.66, 0.0), 4.40, 3.60, 1.15, 0.0, "roof_terracotta", 2.4, Color(1.0, 0.95, 0.90), true, false, "plaster_timber_cream", true)
	_mats.add_solid_prop_box(s, "ShelterBench", Vector3(0.0, 0.32, -0.82), Vector3(2.40, 0.64, 0.60), Vector3.ZERO, "wood_oak_furniture", 1.8, Color.WHITE, LAYER_SOLID, true)

	var sl: OmniLight3D = OmniLight3D.new()
	sl.name = "ShelterLanternLight"
	sl.position = Vector3(0.0, 2.35, 1.35)
	sl.light_color = Color("#FFD288")
	sl.light_energy = 1.40
	sl.omni_range = 11.0
	sl.shadow_enabled = false
	s.add_child(sl)
	_register_light(sl, true, 0.07, 1.4)
	var c_l: int = s.get_child_count()
	R27Props3D.add_3d_lantern(s, _mats, "ShelterLantern", Vector3(0.0, 2.02, 1.35), 0.38, 0.46, 1.45, true)
	for ci in range(c_l, s.get_child_count()):
		_rename_child_meshes_prefix(s.get_child(ci), "Lantern_")
	var bench_world: Vector3 = pos + (Basis(Vector3.UP, deg_to_rad(yaw_deg)) * Vector3(0.0, 0.0, -0.82))
	_record_audit("wayfarer_shelter", "prop", bench_world, Vector3(2.40, 0.64, 0.60), pos.y, s)


func _build_notice_board(parent: Node3D, pos: Vector3, yaw_deg: float) -> void:
	var nb: Node3D = Node3D.new()
	nb.name = "OutskirtsNoticeBoard"
	nb.position = pos
	nb.rotation_degrees.y = yaw_deg
	parent.add_child(nb)
	_mats.add_solid_prop_box(nb, "BoardPlinth", Vector3(0.0, 0.28, 0.0), Vector3(2.20, 0.52, 0.42), Vector3.ZERO, "curb_stone", 1.8, Color(0.92, 0.90, 0.86), LAYER_SOLID, true)
	for sx: float in [-0.95, 0.95]:
		_mats.add_solid_prop_box(nb, "BoardPost_%.1f" % sx, Vector3(sx, 1.15, 0.0), Vector3(0.20, 2.36, 0.20), Vector3.ZERO, "timber_beam_dark", 1.6, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(nb, "BoardBacking", Vector3(0.0, 1.45, 0.0), Vector3(1.86, 1.26, 0.16), Vector3.ZERO, "bounty_board_parchment", 1.8, Color.WHITE, LAYER_SOLID, true)
	_mats.add_sloped_roof(nb, "BoardCanopy", Vector3(0.0, 2.28, 0.0), 2.30, 0.68, 0.36, 0.0, "roof_terracotta", 1.6, Color.WHITE, true, false, "timber_beam_dark", true)
	_record_audit("outskirts_notice_board", "prop", pos, Vector3(2.2, 2.4, 0.5), pos.y, nb)


func _add_hay_bale(parent: Node3D, hname: String, pos: Vector3, yaw_deg: float) -> void:
	_mats.add_solid_prop_box(
		parent, hname, pos + Vector3(0.0, 0.40, 0.0), Vector3(1.18, 0.84, 0.88),
		Vector3(0.0, yaw_deg, 0.0), "plaster_warm_ochre", 1.4, Color(1.06, 0.88, 0.42), LAYER_SOLID, true
	)
	_record_audit(hname.to_lower(), "prop", pos, Vector3(1.18, 0.84, 0.88), pos.y, parent)


func _build_hand_cart(parent: Node3D, pos: Vector3, yaw_deg: float) -> void:
	var c: Node3D = Node3D.new()
	c.name = "WayfarerHandCart"
	c.position = pos
	c.rotation_degrees.y = yaw_deg
	parent.add_child(c)
	for wx: float in [-0.78, 0.78]:
		var wh: Node3D = Node3D.new()
		wh.name = "Wheel_%.0f" % wx
		wh.position = Vector3(wx, 0.46, 0.0)
		wh.rotation_degrees.z = 90.0
		c.add_child(wh)
		_mats.add_solid_cylinder(wh, "Rim", Vector3(0.0, -0.07, 0.0), 0.46, 0.14, "timber_beam_dark", 10, 1.2, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(c, "CartBed", Vector3(0.0, 0.56, 0.0), Vector3(1.36, 0.42, 1.85), Vector3.ZERO, "wood_planks_oak", 1.6, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(c, "CartSack", Vector3(0.0, 0.90, -0.15), Vector3(0.84, 0.42, 0.96), Vector3.ZERO, "sail_cloth_cream", 1.2, Color(0.95, 0.89, 0.78), LAYER_SOLID, true)
	_record_audit("wayfarer_hand_cart", "prop", pos, Vector3(1.7, 1.1, 1.9), pos.y, c)


# ---------------------------------------------------------------------------
# C2. Zone 2 — West Golden Wheat Terraces & Countryside Windmill
# ---------------------------------------------------------------------------
func _build_zone2_wheat_terraces_and_mill() -> void:
	var g: Node3D = _make_group("Zone2_WheatTerracesAndMill")

	# Smooth earthen-stone ramp 0->1 (x = -27.5..-37.0, z = -203..-197, Y = 9.0 -> 10.8m)
	_add_sloped_x_slab(
		g, "WheatRamp01_Ramp",
		-37.00, -27.50, -203.00, -197.00, WHEAT_T1_Y, BASE_Y, 8.20, 8.20,
		"dirt_path_moss", 3.4, Color(0.98, 0.94, 0.86), LAYER_WALKABLE
	)
	for rz: float in [-203.16, -196.84]:
		_add_sloped_x_slab(
			g, "WheatRamp01_Curb_%.0f" % rz,
			-37.00, -27.50, rz - 0.14, rz + 0.14, WHEAT_T1_Y + 0.34, BASE_Y + 0.34, BASE_Y - 0.10, BASE_Y - 0.10,
			"curb_stone", 2.4, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL
		)

	# Smooth earthen-stone ramp 1->2 (x = -42.5..-51.0, z = -232.5..-226.5, Y = 10.8 -> 12.2m)
	_add_sloped_x_slab(
		g, "WheatRamp12_Ramp",
		-51.00, -42.50, -232.50, -226.50, WHEAT_T2_Y, WHEAT_T1_Y, 9.80, 9.80,
		"dirt_path_moss", 3.4, Color(0.98, 0.94, 0.86), LAYER_WALKABLE
	)
	for rz2: float in [-232.66, -226.34]:
		_add_sloped_x_slab(
			g, "WheatRamp12_Curb_%.0f" % rz2,
			-51.00, -42.50, rz2 - 0.14, rz2 + 0.14, WHEAT_T2_Y + 0.34, WHEAT_T1_Y + 0.34, WHEAT_T1_Y - 0.10, WHEAT_T1_Y - 0.10,
			"curb_stone", 2.4, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL
		)

	# Stone retaining masonry trim & split-rail fences along terrace drop-offs (clear of ramps!)
	_add_retaining_parapet_x(g, "T1Wall_EastS", -37.00, -196.64, -184.00, BASE_Y, WHEAT_T1_Y)
	_add_retaining_parapet_x(g, "T1Wall_EastN", -37.00, -248.00, -203.36, BASE_Y, WHEAT_T1_Y)
	_add_retaining_parapet_z(g, "T1Wall_South", -86.00, -37.65, -184.00, BASE_Y, WHEAT_T1_Y)
	_add_retaining_parapet_x(g, "T2Wall_EastS", -51.00, -226.14, -216.00, WHEAT_T1_Y, WHEAT_T2_Y)
	_add_retaining_parapet_x(g, "T2Wall_EastN", -51.00, -248.00, -232.86, WHEAT_T1_Y, WHEAT_T2_Y)
	_add_retaining_parapet_z(g, "T2Wall_South", -86.00, -51.65, -216.00, WHEAT_T1_Y, WHEAT_T2_Y)
	# Frame NW Meadow Ridge cleanly behind Tier 1/2 wheat (0 bare dark greybox plateau!)
	_add_retaining_parapet_z(g, "NWRidgeWall_W", -85.20, -51.65, -248.00, WHEAT_T2_Y, 12.60)
	_add_retaining_parapet_z(g, "NWRidgeWall_E", -50.65, -34.60, -248.00, WHEAT_T1_Y, 12.60)
	_add_split_rail_fence(g, "NWRidgeEastFence", Vector3(-34.60, 12.60, -287.50), Vector3(-34.60, 12.60, -248.60))
	for nwb: Array in [
		[-79.0, 12.42, -256.0, Vector3(1.3, 1.2, 1.3), 24.0, true],
		[-64.0, 12.48, -263.5, Vector3(1.5, 1.4, 1.4), -38.0, false],
		[-48.5, 12.44, -255.0, Vector3(1.2, 1.1, 1.2), 52.0, true],
		[-41.0, 12.50, -271.0, Vector3(1.4, 1.3, 1.3), -16.0, false],
	]:
		_add_outskirts_boulder(
			g, "NWRidgeBoulder_%.0f" % absf(float(nwb[0])),
			Vector3(float(nwb[0]), float(nwb[1]), float(nwb[2])),
			nwb[3] as Vector3, float(nwb[4]), bool(nwb[5]), 12.7, 12.60
		)

	# Rustic oak fences framing wheat fields (clear of slime_west_1..3 & slime_terrace_1)
	_add_split_rail_fence(g, "WheatFence_SouthVerge", Vector3(-44.0, BASE_Y, -163.5), Vector3(-76.0, BASE_Y, -163.5))
	_add_split_rail_fence(g, "WheatFence_T1_East", Vector3(-39.2, WHEAT_T1_Y, -186.5), Vector3(-39.2, WHEAT_T1_Y, -194.5))
	_add_split_rail_fence(g, "WheatFence_T1_Mill", Vector3(-69.5, WHEAT_T1_Y, -212.5), Vector3(-56.0, WHEAT_T1_Y, -212.5))

	# Countryside Stone Windmill Barn (`OutskirtsFarmMill`) at (-58, 10.8, -208)
	_build_countryside_windmill(g, Vector3(-58.0, WHEAT_T1_Y, -208.0), 38.0)

	# Hay bales & flour sacks near Windmill
	_add_hay_bale(g, "MillHayBale_1", Vector3(-61.5, WHEAT_T1_Y, -202.2), 24.0)
	_add_hay_bale(g, "MillHayBale_2", Vector3(-62.8, WHEAT_T1_Y, -203.0), -18.0)
	_add_barrel(g, "MillBarrel_1", Vector3(-54.6, WHEAT_T1_Y, -205.2), 1.0, 20.0)


func _add_retaining_parapet_x(parent: Node3D, pname: String, x_wall: float, z0: float, z1: float, y_low: float, y_high: float) -> void:
	var length: float = absf(z1 - z0)
	if length < 0.5:
		return
	var cz: float = (z0 + z1) * 0.5
	_mats.add_solid_prop_box(
		parent, pname + "_Face", Vector3(x_wall - 0.14, (y_low + y_high) * 0.5, cz),
		Vector3(0.44, (y_high - y_low) - 0.04, maxf(0.2, length - 0.08)), Vector3.ZERO,
		"stone_foundation", 3.4, Color(0.92, 0.90, 0.86), LAYER_SOLID, true
	)
	_mats.add_solid_prop_box(
		parent, pname + "_Cope", Vector3(x_wall - 0.22, y_high + 0.17, cz),
		Vector3(0.56, 0.30, length + 0.08), Vector3.ZERO,
		"curb_stone", 2.8, Color(0.98, 0.95, 0.90), LAYER_SOLID | LAYER_GUARDRAIL, true
	)
	_add_split_rail_fence(parent, pname + "_Fence", Vector3(x_wall - 0.28, y_high, z0 + 0.4), Vector3(x_wall - 0.28, y_high, z1 - 0.4))


func _add_retaining_parapet_z(parent: Node3D, pname: String, x0: float, x1: float, z_wall: float, y_low: float, y_high: float) -> void:
	var length: float = absf(x1 - x0)
	if length < 0.5:
		return
	var cx: float = (x0 + x1) * 0.5
	_mats.add_solid_prop_box(
		parent, pname + "_Face", Vector3(cx, (y_low + y_high) * 0.5, z_wall - 0.14),
		Vector3(maxf(0.2, length - 0.08), (y_high - y_low) - 0.04, 0.44), Vector3.ZERO,
		"stone_foundation", 3.4, Color(0.92, 0.90, 0.86), LAYER_SOLID, true
	)
	_mats.add_solid_prop_box(
		parent, pname + "_Cope", Vector3(cx, y_high + 0.17, z_wall - 0.22),
		Vector3(length + 0.08, 0.30, 0.56), Vector3.ZERO,
		"curb_stone", 2.8, Color(0.98, 0.95, 0.90), LAYER_SOLID | LAYER_GUARDRAIL, true
	)
	_add_split_rail_fence(parent, pname + "_Fence", Vector3(x0 + 0.4, y_high, z_wall - 0.28), Vector3(x1 - 0.4, y_high, z_wall - 0.28))


func _build_countryside_windmill(parent: Node3D, pos: Vector3, yaw_deg: float) -> void:
	var m: Node3D = Node3D.new()
	m.name = "OutskirtsFarmMill"
	m.position = pos
	m.rotation_degrees.y = yaw_deg
	parent.add_child(m)

	# Stone plinth, lower stone mill barn, upper plaster loft, terracotta roof & chimney
	_mats.add_solid_prop_box(m, "MillPlinth", Vector3(0.0, 0.18, 0.0), Vector3(5.60, 0.44, 5.60), Vector3.ZERO, "curb_stone", 2.8, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(m, "MillStoneBase", Vector3(0.0, 2.30, 0.0), Vector3(4.90, 3.80, 4.90), Vector3.ZERO, "stone_foundation", 3.2, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(m, "MillUpperLoft", Vector3(0.0, 5.95, 0.0), Vector3(4.30, 3.50, 4.30), Vector3.ZERO, "plaster_timber_cream", 3.2, Color.WHITE, LAYER_SOLID, true)
	_mats.add_sloped_roof(m, "MillRoof", Vector3(0.0, 7.72, 0.0), 5.10, 5.10, 2.15, 0.0, "roof_terracotta", 2.6, Color(1.0, 0.94, 0.88), true, false, "plaster_timber_cream", true)
	_mats.add_solid_prop_box(m, "MillChimney", Vector3(-1.55, 8.60, -1.25), Vector3(0.76, 2.20, 0.76), Vector3.ZERO, "hearth_brick_stone", 2.0, Color.WHITE, LAYER_SOLID, true)

	# Timber porch & 3D static barn door (ZERO flat door_oak_arched!)
	_mats.add_solid_prop_box(m, "MillPorchDeck", Vector3(0.0, 0.10, 3.05), Vector3(2.80, 0.24, 1.35), Vector3.ZERO, "wood_planks_oak", 1.8, Color.WHITE, LAYER_WALKABLE, true)
	for px: float in [-1.20, 1.20]:
		_mats.add_solid_prop_box(m, "MillPorchPost_%.1f" % px, Vector3(px, 1.48, 3.55), Vector3(0.20, 2.52, 0.20), Vector3.ZERO, "timber_beam_dark", 1.6, Color.WHITE, LAYER_SOLID, true)
	_mats.add_sloped_roof(m, "MillPorchRoof", Vector3(0.0, 2.75, 3.12), 3.10, 1.48, 0.64, 0.0, "roof_terracotta", 2.0, Color.WHITE, true, false, "timber_beam_dark", true)
	R30Kit.build_3d_static_door(m, _mats, "MillBarn3DDoor", Vector3(0.0, 0.22, 2.46), 1.86, 2.48, 0.0, "cottage", true)

	# Warm leaded windows & lantern
	for wz_y: float in [2.35, 5.85]:
		var wz: float = 2.50 if wz_y < 4.0 else 2.20
		_mats.add_solid_prop_box(m, "MillWinE_%.1f" % wz_y, Vector3(wz, wz_y, 0.0), Vector3(0.16, 1.25, 1.05), Vector3.ZERO, "window_warm_leaded", 1.4, Color(1.06, 0.98, 0.86), LAYER_SOLID, true)
		_mats.add_solid_prop_box(m, "MillWinW_%.1f" % wz_y, Vector3(-wz, wz_y, 0.0), Vector3(0.16, 1.25, 1.05), Vector3.ZERO, "window_warm_leaded", 1.4, Color(1.06, 0.98, 0.86), LAYER_SOLID, true)

	var ml: OmniLight3D = OmniLight3D.new()
	ml.name = "MillPorchLight"
	ml.position = Vector3(0.0, 2.45, 3.65)
	ml.light_color = Color("#FFD288")
	ml.light_energy = 1.55
	ml.omni_range = 12.0
	ml.shadow_enabled = false
	m.add_child(ml)
	_register_light(ml, true, 0.08, 1.2)
	var c_l: int = m.get_child_count()
	R27Props3D.add_3d_lantern(m, _mats, "MillPorchLantern", Vector3(1.20, 2.25, 3.74), 0.42, 0.50, 1.45, true)
	for ci in range(c_l, m.get_child_count()):
		_rename_child_meshes_prefix(m.get_child(ci), "Lantern_")

	# Rotating 4-sail oak-and-canvas windmill blades (hub raised +1.1m to y = 7.45m, tip radius 3.42m -> >= 0.64m clear above porch roof!)
	_farm_windmill_rotor = Node3D.new()
	_farm_windmill_rotor.name = "FarmWindmillRotor"
	_farm_windmill_rotor.position = Vector3(0.0, 7.45, 2.65)
	_farm_windmill_rotor.rotation_degrees.z = 24.0
	_farm_windmill_rotor.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	m.add_child(_farm_windmill_rotor)
	_mats.mark_no_batch(_farm_windmill_rotor)

	var hub_mi: MeshInstance3D = MeshInstance3D.new()
	hub_mi.name = "MillHub"
	hub_mi.mesh = _mats.make_box_mesh(Vector3(0.58, 0.58, 0.96), "timber_beam_dark", 1.4, Color.WHITE)
	_farm_windmill_rotor.add_child(hub_mi)

	for bi in range(4):
		var blade: Node3D = Node3D.new()
		blade.name = "MillBlade_%d" % bi
		blade.rotation_degrees.z = float(bi) * 90.0
		_farm_windmill_rotor.add_child(blade)

		var spar: MeshInstance3D = MeshInstance3D.new()
		spar.name = "BladeSpar"
		spar.mesh = _mats.make_box_mesh(Vector3(0.18, 3.20, 0.18), "timber_beam_dark", 2.0, Color.WHITE)
		spar.position = Vector3(0.0, 1.82, 0.16)
		blade.add_child(spar)

		var sail: MeshInstance3D = MeshInstance3D.new()
		sail.name = "BladeSail"
		sail.mesh = _mats.make_box_mesh(Vector3(0.94, 2.55, 0.05), "sail_cloth_cream", 2.0, Color(1.04, 1.00, 0.92))
		sail.material_override = _mats.get_world_mat("sail_cloth_cream", Vector2.ONE, Color(1.04, 1.00, 0.92), false, true)
		sail.position = Vector3(0.40, 2.02, 0.24)
		sail.rotation_degrees.y = 8.0
		blade.add_child(sail)

	_record_audit("outskirts_farm_mill", "landmark", pos, Vector3(5.6, 8.8, 6.2), pos.y, m)


# ---------------------------------------------------------------------------
# C3. Zone 3 — East Birch-Pine Brook Woods, Timber Bridge & Vista Overlook
# ---------------------------------------------------------------------------
func _build_zone3_brook_woods_and_vista() -> void:
	var g: Node3D = _make_group("Zone3_BrookWoodsAndVista")

	# 1. Flowing Emerald Brook Water Sheet (Y = 7.90m, z = -245.5 -> -153.6) + Spring & Coastal Waterfalls
	_build_brook_water_and_waterfalls(g)

	# 2. Brook bank safety boulders & mossy curbs + two walkable ford ramps (0 stuck!)
	_build_brook_banks_and_fords(g)

	# 3. Walkable Arched Timber Footbridge at (+52.0, 9.0, -196.0)
	_build_brook_timber_arch_bridge(g)

	# 4. Southern Cliff Panorama Overlook (`WindbellVistaOverlook`) at (+58.0, 10.6, -158.0)
	_build_vista_overlook_deck(g)


func _build_brook_water_and_waterfalls(parent: Node3D) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps: int = 18
	var z_start: float = -245.5
	var z_end: float = -153.6
	for i in range(steps):
		var z0: float = lerpf(z_start, z_end, float(i) / float(steps))
		var z1: float = lerpf(z_start, z_end, float(i + 1) / float(steps))
		var cx0: float = _brook_cx(z0)
		var cx1: float = _brook_cx(z1)
		var hw: float = 2.34
		var p00: Vector3 = Vector3(cx0 - hw, BROOK_WATER_Y, z0)
		var p10: Vector3 = Vector3(cx0 + hw, BROOK_WATER_Y, z0)
		var p01: Vector3 = Vector3(cx1 - hw, BROOK_WATER_Y, z1)
		var p11: Vector3 = Vector3(cx1 + hw, BROOK_WATER_Y, z1)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(0.0, float(i) * 0.5)); st.add_vertex(p00)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(1.0, float(i) * 0.5)); st.add_vertex(p10)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(1.0, float(i + 1) * 0.5)); st.add_vertex(p11)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(0.0, float(i) * 0.5)); st.add_vertex(p00)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(1.0, float(i + 1) * 0.5)); st.add_vertex(p11)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(0.0, float(i + 1) * 0.5)); st.add_vertex(p01)
	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	var wmat: ShaderMaterial = _mats.get_emerald_water_mat(false, Vector2(0.0, 1.0), 18.0, 0.08, 0.94)
	_water_mats.append(wmat)
	var bmi: MeshInstance3D = MeshInstance3D.new()
	bmi.name = "OutskirtsBrookWater"
	bmi.mesh = mesh
	bmi.material_override = wmat
	bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(bmi)
	_mats.mark_no_batch(bmi)

	# Northern Spring Waterfall Rock at (+52.0, 11.6, -246.0) — separated & staggered Y (0 ZF2, COL2/SF safe)
	_add_outskirts_boulder(parent, "SpringRock_W", Vector3(47.6, 8.80, -245.8), Vector3(1.5, 2.2, 1.5), 18.0, true, 10.0, BASE_Y)
	_add_outskirts_boulder(parent, "SpringRock_E", Vector3(56.6, 8.92, -245.8), Vector3(1.6, 2.3, 1.5), -24.0, true, 10.0, BASE_Y)
	_add_outskirts_boulder(parent, "SpringRock_Back", Vector3(52.0, 11.2, -247.8), Vector3(1.8, 1.8, 1.6), 45.0, true, 10.5, 11.6)
	var wf_sp_mat: ShaderMaterial = _mats.get_waterfall_mat(1.50)
	_water_mats.append(wf_sp_mat)
	_mats.add_r27_glb_instance(parent, "BrookSpringWaterfallSheet", "curved_waterfall_sheet.glb", Vector3(52.0, 11.5, -246.0), Vector3(0.75, 0.34, 0.65), 0.0, {"_all": wf_sp_mat}, false, false)

	# Southern Coastal Waterfall Drop into sea at (+50.0, -0.7, -153.5)
	_mats.add_solid_prop_box(parent, "BrookCoastalCliffBack", Vector3(50.0, 3.575, -153.10), Vector3(4.52, 7.85, 0.72), Vector3.ZERO, "water_stone_moss", 3.2, Color(0.54, 0.62, 0.60), LAYER_SOLID, true)
	var wf_coast_mat: ShaderMaterial = _mats.get_waterfall_mat(1.65)
	_water_mats.append(wf_coast_mat)
	_mats.add_r27_glb_instance(parent, "BrookCoastalWaterfallSheet", "curved_waterfall_sheet.glb", Vector3(50.0, BROOK_WATER_Y, -153.4), Vector3(0.84, 0.72, 0.80), 0.0, {"_all": wf_coast_mat}, false, false)
	# Coastal parapet weir + bank piers (Z = -154.05, strictly clear of 52.30 bank seam)
	_mats.add_solid_prop_box(parent, "BrookCoastalWeirPier_W", Vector3(47.30, 8.63, -154.05), Vector3(0.54, 2.30, 0.54), Vector3.ZERO, "stone_foundation", 2.2, Color(0.88, 0.88, 0.84), LAYER_SOLID | LAYER_GUARDRAIL, true)
	_mats.add_solid_prop_box(parent, "BrookCoastalWeirPier_E", Vector3(52.72, 8.63, -154.05), Vector3(0.54, 2.30, 0.54), Vector3.ZERO, "stone_foundation", 2.2, Color(0.88, 0.88, 0.84), LAYER_SOLID | LAYER_GUARDRAIL, true)
	_mats.add_solid_prop_box(parent, "BrookCoastalWeirRail", Vector3(50.0, 9.52, -154.05), Vector3(4.60, 1.12, 0.40), Vector3.ZERO, "curb_stone", 2.4, Color(0.92, 0.90, 0.86), LAYER_SOLID | LAYER_GUARDRAIL, true)


func _build_brook_banks_and_fords(parent: Node3D) -> void:
	# Intermittent mossy bank boulders along west & east brook edges (clear of bridge z=-198..-194 & vista ramp z=-163.5..-158.5)
	var bank_zs: Array[float] = [-170.0, -187.0, -206.0, -217.0, -234.0]
	for bi in range(bank_zs.size()):
		var bz: float = bank_zs[bi]
		var cx: float = _brook_cx(bz)
		_add_outskirts_boulder(parent, "BrookBankBoulderW_%d" % bi, Vector3(cx - 2.9, BASE_Y - 0.15, bz), Vector3(0.68, 0.62, 0.72), float(bi) * 37.0, false, BASE_Y + 0.2, BASE_Y)
		_add_outskirts_boulder(parent, "BrookBankBoulderE_%d" % bi, Vector3(cx + 2.9, BASE_Y - 0.15, bz - 2.0), Vector3(0.72, 0.65, 0.68), float(bi) * 53.0, true, BASE_Y + 0.2, BASE_Y)

	# Two walkable mossy stone ford ramps out of the brook channel (prevents ever getting trapped in brook)
	_add_sloped_x_slab(parent, "BrookFordRamp_W", 47.50, 50.80, -183.50, -179.50, BASE_Y, BROOK_BED_Y, 7.20, 7.20, "water_stone_moss", 2.8, Color(0.84, 0.90, 0.86), LAYER_WALKABLE)
	_add_sloped_x_slab(parent, "BrookFordRamp_E", 53.20, 56.50, -228.50, -224.50, BROOK_BED_Y, BASE_Y, 7.20, 7.20, "water_stone_moss", 2.8, Color(0.84, 0.90, 0.86), LAYER_WALKABLE)


func _build_brook_timber_arch_bridge(parent: Node3D) -> void:
	var g: Node3D = Node3D.new()
	g.name = "OutskirtsBrookTimberBridge"
	parent.add_child(g)

	var x_start: float = 45.00
	var x_end: float = 59.00
	var segs: int = 6
	var half_w: float = 2.10
	var z_c: float = -196.00

	for si in range(segs):
		var x0: float = lerpf(x_start, x_end, float(si) / float(segs))
		var x1: float = lerpf(x_start, x_end, float(si + 1) / float(segs)) - 0.004
		var t0: float = (x0 - x_start) / (x_end - x_start)
		var t1: float = (x1 - x_start) / (x_end - x_start)
		var y0: float = 9.035 + 0.615 * sin(t0 * PI)
		var y1: float = 9.035 + 0.615 * sin(t1 * PI)
		_add_sloped_x_slab(
			g, "BrookBridge_Deck_%d" % si,
			x0, x1, z_c - half_w, z_c + half_w, y0, y1, y0 - 0.28, y1 - 0.28,
			"wood_deck_bridge", 2.4, Color(0.98, 0.90, 0.78), LAYER_WALKABLE
		)
		for sz_sgn: float in [-1.0, 1.0]:
			var z0r: float = z_c + sz_sgn * 1.92 - 0.12
			var z1r: float = z_c + sz_sgn * 1.92 + 0.12
			_add_sloped_x_slab(
				g, "BrookBridge_Rail_%d_%d" % [si, int(sz_sgn)],
				x0, x1, z0r, z1r, y0 + 1.00, y1 + 1.00, y0 + 0.84, y1 + 0.84,
				"wood_oak_furniture", 2.0, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL
			)
			_add_sloped_x_slab(
				g, "BrookBridge_Curb_%d_%d" % [si, int(sz_sgn)],
				x0, x1, z0r, z1r, y0 + 0.24, y1 + 0.24, y0, y1,
				"timber_beam_dark", 2.0, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL
			)

	# Bridge end posts, stone bank abutments & timber trestle bents grounded to brook bed
	for x_post: float in [45.2, 48.8, 52.0, 55.2, 58.8]:
		var tp: float = (x_post - x_start) / (x_end - x_start)
		var yp: float = 9.035 + 0.615 * sin(tp * PI)
		for sz_p: float in [-1.92, 1.92]:
			_mats.add_solid_prop_box(
				g, "BrookBridge_Post_%.0f_%.0f" % [x_post, sz_p],
				Vector3(x_post, yp + 0.56, z_c + sz_p), Vector3(0.30, 1.24, 0.30),
				Vector3.ZERO, "timber_beam_dark", 1.6, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true
			)
	for x_bent: float in [48.6, 55.4]:
		var yb: float = 9.035 + 0.615 * sin(((x_bent - x_start) / (x_end - x_start)) * PI)
		for sz_b: float in [-1.85, 1.85]:
			_mats.add_solid_prop_box(
				g, "BrookBridge_Bent_%.0f_%.0f" % [x_bent, sz_b],
				Vector3(x_bent, (BROOK_BED_Y - 0.12 + yb - 0.30) * 0.5, z_c + sz_b),
				Vector3(0.34, (yb - 0.30) - (BROOK_BED_Y - 0.12), 0.34), Vector3.ZERO,
				"timber_beam_dark", 2.0, Color.WHITE, LAYER_SOLID, true
			)

	_add_outskirts_lantern_post(g, "BrookBridgeLamp_W", Vector3(45.2, BASE_Y, z_c + 2.45), 45.0, true, 1.40, 12.0, 0.8)
	var mid_br_brook_y: float = 9.035 + 0.615 * sin(((52.4 - x_start) / (x_end - x_start)) * PI)
	_record_audit("bridge_east_brook_timber", "landmark", Vector3(52.4, mid_br_brook_y, z_c), Vector3(14.0, 1.4, 4.2), mid_br_brook_y, g)


func _build_vista_overlook_deck(parent: Node3D) -> void:
	var g: Node3D = Node3D.new()
	g.name = "WindbellVistaOverlook"
	parent.add_child(g)

	# 1. Wide Smooth Ramp-Bridge from (+46.0, 9.0) across the brook up to (+53.8, 10.6)
	_add_sloped_x_slab(
		g, "VistaOverlook_Ramp",
		46.00, 53.80, -163.40, -158.60, BASE_Y, VISTA_Y, BASE_Y - 0.34, VISTA_Y - 0.34,
		"wood_deck_bridge", 2.4, Color(0.98, 0.90, 0.78), LAYER_WALKABLE
	)
	for rz: float in [-163.52, -158.48]:
		_add_sloped_x_slab(
			g, "VistaOverlook_RampRail_%.0f" % rz,
			46.00, 53.80, rz - 0.12, rz + 0.12, BASE_Y + 0.98, VISTA_Y + 0.98, BASE_Y + 0.82, VISTA_Y + 0.82,
			"wood_oak_furniture", 2.0, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL
		)
		_add_sloped_x_slab(
			g, "VistaOverlook_RampCurb_%.0f" % rz,
			46.00, 53.80, rz - 0.12, rz + 0.12, BASE_Y + 0.24, VISTA_Y + 0.24, BASE_Y - 0.04, VISTA_Y - 0.04,
			"timber_beam_dark", 2.0, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL
		)
	# Supporting stone piers under vista ramp clear of water
	for rx_p: float in [46.6, 53.3]:
		var ry_p: float = lerpf(BASE_Y, VISTA_Y, (rx_p - 46.0) / 7.8)
		_mats.add_solid_prop_box(
			g, "VistaRamp_Support_%.0f" % rx_p,
			Vector3(rx_p, (BROOK_BED_Y - 0.2 + ry_p - 0.34) * 0.5, -161.0),
			Vector3(0.68, (ry_p - 0.34) - (BROOK_BED_Y - 0.2), 4.90), Vector3.ZERO,
			"stone_foundation", 2.6, Color.WHITE, LAYER_SOLID, true
		)

	# 2. Cantilevered Oak Viewing Balcony jutting south over the cliff (x = +55.4..+61.4, z = -153.46..-150.20)
	_add_grounded_box(g, "VistaBalcony_Deck", 55.40, 61.40, -153.46, -150.20, VISTA_Y - 0.32, VISTA_Y + 0.025, "wood_deck_bridge", 2.4, Color(0.98, 0.90, 0.78), LAYER_WALKABLE)
	for bx: float in [55.9, 58.4, 60.9]:
		_mats.add_solid_prop_box(
			g, "VistaBalcony_Strut_%.0f" % bx,
			Vector3(bx, VISTA_Y - 1.35, -152.10), Vector3(0.32, 0.36, 3.60),
			Vector3(38.0, 0.0, 0.0), "timber_beam_dark", 2.0, Color.WHITE, LAYER_SOLID, true
		)

	# Continuous guardrails around all open edges of Overlook & Balcony (perpendicular ends inset 0.28m -> 0 corner overlap!)
	_add_split_rail_fence(g, "VistaBal_S", Vector3(55.55, VISTA_Y + 0.025, -150.35), Vector3(61.25, VISTA_Y + 0.025, -150.35))
	_add_split_rail_fence(g, "VistaBal_W", Vector3(55.55, VISTA_Y + 0.025, -153.50), Vector3(55.55, VISTA_Y + 0.025, -150.63))
	_add_split_rail_fence(g, "VistaBal_E", Vector3(61.25, VISTA_Y + 0.025, -153.50), Vector3(61.25, VISTA_Y + 0.025, -150.63))
	_add_split_rail_fence(g, "VistaDeck_SW", Vector3(54.23, VISTA_Y, -153.65), Vector3(55.45, VISTA_Y, -153.65))
	_add_split_rail_fence(g, "VistaDeck_SE", Vector3(61.35, VISTA_Y, -153.65), Vector3(64.07, VISTA_Y, -153.65))
	_add_split_rail_fence(g, "VistaDeck_W", Vector3(53.95, VISTA_Y, -158.45), Vector3(53.95, VISTA_Y, -153.65))
	_add_split_rail_fence(g, "VistaDeck_N", Vector3(53.95, VISTA_Y, -163.35), Vector3(64.07, VISTA_Y, -163.35))
	_add_split_rail_fence(g, "VistaDeck_E", Vector3(64.35, VISTA_Y, -163.35), Vector3(64.35, VISTA_Y, -153.65))

	# 3D Brass Spyglass on Tripod at (+58.0, 10.6, -152.2) pointing straight south toward Cross-Sea Bridge & Windbell City!
	var sg: Node3D = Node3D.new()
	sg.name = "VistaBrassSpyglass"
	sg.position = Vector3(58.0, VISTA_Y + 0.025, -152.2)
	sg.rotation_degrees.y = 18.0
	g.add_child(sg)
	for li in range(3):
		var la: float = float(li) * 120.0
		_mats.add_solid_prop_box(sg, "TripodLeg_%d" % li, Vector3(cos(deg_to_rad(la)) * 0.16, 0.56, sin(deg_to_rad(la)) * 0.16), Vector3(0.08, 1.18, 0.08), Vector3(12.0, -la + 90.0, 0.0), "timber_beam_dark", 1.2, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(sg, "SpyglassMount", Vector3(0.0, 1.15, 0.0), Vector3(0.22, 0.18, 0.22), Vector3.ZERO, "plaster_warm_ochre", 0.6, Color(1.24, 0.98, 0.42), LAYER_SOLID, true)
	_mats.add_solid_prop_box(sg, "SpyglassBarrel", Vector3(0.0, 1.28, 0.08), Vector3(0.16, 0.16, 0.92), Vector3(-6.0, 0.0, 0.0), "plaster_warm_ochre", 0.8, Color(1.30, 1.04, 0.46), LAYER_SOLID, true)
	_record_audit("vista_brass_spyglass", "prop", Vector3(58.0, VISTA_Y + 0.025, -152.2), Vector3(0.6, 1.4, 0.9), VISTA_Y + 0.025, sg)

	# Vista Plaque Pedestal at (+58.0, 10.6, -156.8) + Bench & Lantern
	_mats.add_solid_prop_box(g, "VistaPlaquePedestal", Vector3(58.0, VISTA_Y + 0.51, -156.8), Vector3(0.92, 1.10, 0.54), Vector3.ZERO, "curb_stone", 1.6, Color(0.98, 0.95, 0.90), LAYER_SOLID, true)
	_record_audit("vista_plaque_pedestal", "prop", Vector3(58.0, VISTA_Y, -156.8), Vector3(0.92, 1.10, 0.54), VISTA_Y, g)
	_build_log_bench(g, "VistaBench", Vector3(62.4, VISTA_Y, -158.0), -90.0)
	_add_outskirts_lantern_post(g, "VistaLamp", Vector3(55.0, VISTA_Y, -154.6), 35.0, true, 1.50, 13.0, 1.7)
	_record_audit("bridge_vista_overlook", "landmark", Vector3(58.0, VISTA_Y, -158.0), Vector3(10.5, 2.0, 10.0), VISTA_Y, g)


# ---------------------------------------------------------------------------
# C4. Zone 4 — North Ancient Wind-Carved Ruins (x=-34..+34, z=-236..-276, Y=12m)
# ---------------------------------------------------------------------------
func _build_zone4_ancient_ruins() -> void:
	var g: Node3D = _make_group("Zone4_NorthAncientRuins")

	# 1. Wide Grand Weathered Stone Steps (x = -6..+6, z = -222.2..-236.0, Y = 9.025 -> 12.0m)
	var st_p0: Vector3 = Vector3(0.0, BASE_Y - 0.015, -222.20)
	var st_p1: Vector3 = Vector3(0.0, RUINS_Y - 0.04, -236.00)
	_mats.add_stair_flight(g, "Outskirts_RuinsGrandStair", st_p0, st_p1, 12.0, 16, "plaza_flagstone", "stone_foundation", 3.6, true, true)
	for sgn: float in [-1.0, 1.0]:
		_add_sloped_z_slab(
			g, "RuinsStair_Cheek_%d" % int(sgn),
			sgn * 6.32 - 0.28, sgn * 6.32 + 0.28, -222.20, -236.00,
			BASE_Y + 0.96, RUINS_Y + 0.96, BASE_Y - 0.15, BASE_Y - 0.15,
			"stone_foundation", 2.8, Color(0.92, 0.90, 0.86), LAYER_SOLID | LAYER_GUARDRAIL
		)
	_add_outskirts_lantern_post(g, "RuinsStairLamp_BotL", Vector3(-6.8, BASE_Y, -222.0), 0.0, false, 1.4, 11.0, 0.2)
	_add_outskirts_lantern_post(g, "RuinsStairLamp_BotR", Vector3( 6.8, BASE_Y, -222.0), 0.0, false, 1.4, 11.0, 0.5)
	_add_outskirts_lantern_post(g, "RuinsStairLamp_TopL", Vector3(-6.8, RUINS_Y, -236.5), 180.0, false, 1.4, 11.0, 0.9)
	_add_outskirts_lantern_post(g, "RuinsStairLamp_TopR", Vector3( 6.8, RUINS_Y, -236.5), 180.0, false, 1.4, 11.0, 1.3)

	# Southern retaining stone wall flanking Grand Steps along z = -236.0 (x = -34..-6.72 & +6.72..+34)
	_add_retaining_parapet_z(g, "RuinsSouthWall_W", -34.00, -6.72, -236.00, BASE_Y, RUINS_Y)
	_add_retaining_parapet_z(g, "RuinsSouthWall_E",  6.72, 34.00, -236.00, BASE_Y, RUINS_Y)

	# 2. Monolithic Carved Twin-Pillar Stone Ruin Archway at z = -243.0 (clear of skeleton patrol rings!)
	var arch_z: float = -243.0
	for sgn_a: float in [-1.0, 1.0]:
		var atag: String = "W" if sgn_a < 0.0 else "E"
		var ax: float = sgn_a * 6.80
		_mats.add_solid_prop_box(g, "RuinArchPlinth_%s" % atag, Vector3(ax, RUINS_Y + 0.25, arch_z), Vector3(2.10, 0.56, 2.10), Vector3.ZERO, "curb_stone", 2.4, Color(0.92, 0.90, 0.85), LAYER_SOLID, true)
		_mats.add_solid_prop_box(g, "RuinArchPillar_%s" % atag, Vector3(ax, RUINS_Y + 3.10, arch_z), Vector3(1.68, 5.20, 1.68), Vector3.ZERO, "stone_foundation", 3.0, Color(0.88, 0.87, 0.84), LAYER_SOLID, true)
		_mats.add_solid_prop_box(g, "RuinArchCap_%s" % atag, Vector3(ax, RUINS_Y + 5.88, arch_z), Vector3(2.04, 0.42, 2.04), Vector3.ZERO, "curb_stone", 2.4, Color(0.95, 0.93, 0.88), LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "RuinArchLintel", Vector3(0.0, RUINS_Y + 6.52, arch_z), Vector3(16.00, 0.92, 1.88), Vector3.ZERO, "curb_stone", 3.2, Color(0.92, 0.90, 0.86), LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "RuinArchKeystone", Vector3(0.0, RUINS_Y + 7.22, arch_z), Vector3(1.40, 0.58, 2.08), Vector3.ZERO, "curb_stone", 1.8, Color(0.98, 0.96, 0.90), LAYER_SOLID, true)
	_record_audit("ruin_arch_pillar_w", "landmark", Vector3(-6.80, RUINS_Y, arch_z), Vector3(2.10, 7.4, 2.10), RUINS_Y, g)
	_record_audit("ruin_arch_pillar_e", "landmark", Vector3(6.80, RUINS_Y, arch_z), Vector3(2.10, 7.4, 2.10), RUINS_Y, g)

	# 3. 8 Broken Fluted Stone Columns strictly outside skeleton patrol loops (x=+-10..+-16, z=-248..-262)
	var col_specs: Array[Array] = [
		[-8.5, -241.0, 3.2], [ 8.5, -241.0, 2.6],
		[-20.5, -247.0, 3.8], [20.5, -247.0, 2.9],
		[-20.5, -257.0, 2.4], [20.5, -257.0, 3.6],
		[-8.5, -266.0, 3.4], [ 8.5, -266.0, 2.8],
	]
	for ci in range(col_specs.size()):
		var cs: Array = col_specs[ci]
		var cx: float = float(cs[0])
		var cz: float = float(cs[1])
		var ch: float = float(cs[2])
		var col_n: Node3D = Node3D.new()
		col_n.name = "RuinFlutedColumn_%d" % ci
		col_n.position = Vector3(cx, RUINS_Y, cz)
		g.add_child(col_n)
		_mats.add_solid_prop_box(col_n, "ColBase", Vector3(0.0, 0.22, 0.0), Vector3(1.38, 0.48, 1.38), Vector3.ZERO, "curb_stone", 2.0, Color(0.90, 0.89, 0.86), LAYER_SOLID, true)
		_mats.add_solid_cylinder(col_n, "ColShaft", Vector3(0.0, 0.44, 0.0), 0.52, ch, "curb_stone", 8, 2.4, Color(0.92, 0.90, 0.86), LAYER_SOLID, true)
		var vn: Node3D = R28Trees.add_3d_cliff_vine(col_n, _mats, "ColVine_%d" % ci, Vector3(0.32, ch * 0.72, 0.32), Vector3(0.62, 0.75, 0.62), float(ci) * 45.0)
		_upgrade_foliage_to_r29_low_sway(vn)
		_record_audit("ruin_column_%d" % ci, "prop", Vector3(cx, RUINS_Y, cz), Vector3(1.38, ch + 0.44, 1.38), RUINS_Y, col_n)

	# 4. Glowing Cyan-Gold Rune Obelisk at (0.0, 12.0, -254.0)
	_build_rune_obelisk(g, Vector3(0.0, RUINS_Y, -254.0))

	# 5. Mossy Ruin Boulders framing the courtyard corners
	for rb_spec: Array in [
		[-25.5, -240.0, Vector3(1.1, 1.0, 1.1), 15.0, false],
		[ 25.5, -240.0, Vector3(1.2, 1.1, 1.0), -22.0, true],
		[-25.5, -267.0, Vector3(1.3, 1.1, 1.2), 48.0, true],
		[ 25.5, -267.0, Vector3(1.2, 1.0, 1.2), -54.0, false],
	]:
		_add_outskirts_boulder(
			g, "RuinBoulder_%.0f_%.0f" % [float(rb_spec[0]), float(rb_spec[1])],
			Vector3(float(rb_spec[0]), RUINS_Y - 0.15, float(rb_spec[1])),
			rb_spec[2] as Vector3, float(rb_spec[3]), bool(rb_spec[4]), RUINS_Y + 0.1, RUINS_Y
		)


func _build_rune_obelisk(parent: Node3D, pos: Vector3) -> void:
	var ob: Node3D = Node3D.new()
	ob.name = "AncientRuneObelisk"
	ob.position = pos
	parent.add_child(ob)

	_mats.add_solid_prop_box(ob, "ObeliskDais1", Vector3(0.0, 0.11, 0.0), Vector3(3.10, 0.26, 3.10), Vector3.ZERO, "curb_stone", 2.4, Color(0.92, 0.90, 0.86), LAYER_SOLID, true)
	_mats.add_solid_prop_box(ob, "ObeliskDais2", Vector3(0.0, 0.34, 0.0), Vector3(2.10, 0.24, 2.10), Vector3.ZERO, "stone_foundation", 2.2, Color(0.86, 0.85, 0.82), LAYER_SOLID, true)
	_mats.add_solid_prop_box(ob, "ObeliskShaft", Vector3(0.0, 2.38, 0.0), Vector3(1.04, 3.88, 1.04), Vector3.ZERO, "curb_stone", 2.2, Color(0.90, 0.92, 0.94), LAYER_SOLID, true)
	_mats.add_solid_prop_box(ob, "ObeliskCrown", Vector3(0.0, 4.46, 0.0), Vector3(0.76, 0.32, 0.76), Vector3.ZERO, "curb_stone", 1.6, Color(0.96, 0.96, 0.94), LAYER_SOLID, true)

	# Glowing cyan & gold rune inlay collars
	var cyan_mat: ShaderMaterial = _mats.get_world_mat("plaster_sage_trim", Vector2.ONE, Color(0.45, 1.32, 1.40), false, false, 1.75, Color(0.32, 0.92, 1.0))
	var gold_mat: ShaderMaterial = _mats.get_world_mat("plaster_warm_ochre", Vector2.ONE, Color(1.42, 1.18, 0.44), false, false, 1.55, Color(1.0, 0.84, 0.32))
	for ry: float in [1.45, 2.55, 3.65]:
		var rmi: MeshInstance3D = MeshInstance3D.new()
		rmi.name = "RuneBand_%.2f" % ry
		rmi.mesh = _mats._build_uv_box_mesh(Vector3(1.12, 0.14, 1.12), 1.0, 0.5, cyan_mat if ry < 3.0 else gold_mat)
		rmi.position = Vector3(0.0, ry, 0.0)
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ob.add_child(rmi)
		_mats.mark_no_batch(rmi)

	_obelisk_crystal = MeshInstance3D.new()
	_obelisk_crystal.name = "ObeliskFloatingCrystal"
	_obelisk_crystal.mesh = _mats._build_uv_box_mesh(Vector3(0.34, 0.52, 0.34), 0.5, 0.5, cyan_mat)
	_obelisk_crystal.position = Vector3(0.0, 4.92, 0.0)
	_obelisk_crystal.rotation_degrees = Vector3(15.0, 45.0, 15.0)
	_obelisk_crystal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ob.add_child(_obelisk_crystal)
	_mats.mark_no_batch(_obelisk_crystal)

	_obelisk_light = OmniLight3D.new()
	_obelisk_light.name = "ObeliskRuneLight"
	_obelisk_light.position = Vector3(0.0, 3.20, 0.90)
	_obelisk_light.light_color = Color("#7CEEFF")
	_obelisk_light.light_energy = 1.90
	_obelisk_light.omni_range = 13.0
	_obelisk_light.omni_attenuation = 1.15
	_obelisk_light.shadow_enabled = false
	ob.add_child(_obelisk_light)
	_outskirts_lights.append(_obelisk_light)

	_record_audit("ancient_rune_obelisk", "landmark", pos, Vector3(3.1, 5.2, 3.1), pos.y, ob)


# ---------------------------------------------------------------------------
# C5. Zone 5 — North Pass Reserved World-Exit & Continuous Perimeters
# ---------------------------------------------------------------------------
func _build_zone5_north_pass_and_perimeters() -> void:
	var g: Node3D = _make_group("Zone5_NorthPassAndPerimeters")

	# Sculpted layered alpine rock outcrops & stepped stone canyon bastions flanking North Pass (0 flat greybox cubes!)
	for sgn: float in [-1.0, 1.0]:
		var tag: String = "W" if sgn < 0.0 else "E"
		_mats.add_solid_prop_box(g, "PassStoneWing_%s" % tag, Vector3(sgn * 15.20, PASS_Y + 0.90, -283.20), Vector3(12.80, 1.80, 12.40), Vector3.ZERO, "stone_foundation", 4.2, Color(0.88, 0.88, 0.85), LAYER_SOLID, true)
		_mats.add_solid_prop_box(g, "PassStoneWingCope_%s" % tag, Vector3(sgn * 15.20, PASS_Y + 1.94, -283.20), Vector3(13.00, 0.28, 12.60), Vector3.ZERO, "curb_stone", 3.2, Color(0.95, 0.93, 0.89), LAYER_SOLID, true)
		_mats.add_solid_prop_box(g, "PassButtressPier_%s" % tag, Vector3(sgn * 8.15, PASS_Y + 1.32, -281.20), Vector3(1.00, 2.64, 1.40), Vector3.ZERO, "stone_foundation", 2.8, Color(0.90, 0.90, 0.87), LAYER_SOLID, true)
		_mats.add_solid_prop_box(g, "PassBoundaryPillar_%s" % tag, Vector3(sgn * 5.20, PASS_Y + 1.85, -282.5), Vector3(1.15, 3.80, 1.15), Vector3.ZERO, "curb_stone", 2.4, Color(0.95, 0.93, 0.89), LAYER_SOLID, true)
		for pr_low: Array in [
			["0", sgn * 6.80, PASS_Y - 0.16, -278.0, Vector3(1.5, 1.8, 1.4), sgn * 22.0, true],
			["1", sgn * 24.80, PASS_Y - 0.08, -280.5, Vector3(2.1, 2.4, 2.0), sgn * -34.0, true],
			["2", sgn * 24.40, PASS_Y - 0.22, -287.2, Vector3(2.0, 2.2, 1.9), sgn * 48.0, false],
		]:
			_add_outskirts_boulder(
				g, "PassRockLow_%s_%s" % [tag, str(pr_low[0])],
				Vector3(float(pr_low[1]), float(pr_low[2]), float(pr_low[3])),
				pr_low[4] as Vector3, float(pr_low[5]), bool(pr_low[6]), PASS_Y + 0.3, PASS_Y
			)
		var cope_top: float = PASS_Y + 2.08
		for pr_hi: Array in [
			["0", sgn * 11.40, cope_top - 0.14, -279.2, Vector3(1.6, 2.0, 1.5), sgn * -18.0, false],
			["1", sgn * 17.60, cope_top - 0.24, -283.8, Vector3(2.1, 2.5, 2.0), sgn * 32.0, true],
			["2", sgn * 11.60, cope_top - 0.06, -287.0, Vector3(1.5, 1.8, 1.5), sgn * 62.0, false],
		]:
			_add_outskirts_boulder(
				g, "PassRockHigh_%s_%s" % [tag, str(pr_hi[0])],
				Vector3(float(pr_hi[1]), float(pr_hi[2]), float(pr_hi[3])),
				pr_hi[4] as Vector3, float(pr_hi[5]), bool(pr_hi[6]), cope_top + 0.3, cope_top
			)

	# Timber Frontier Archway & Lantern Signpost at (0, 12.5, -284.0)
	var arch: Node3D = Node3D.new()
	arch.name = "NorthPassFrontierArchway"
	arch.position = Vector3(0.0, PASS_Y, -284.0)
	g.add_child(arch)
	for ax: float in [-3.85, 3.85]:
		_mats.add_solid_prop_box(arch, "ArchPost_%.1f" % ax, Vector3(ax, 2.35, 0.0), Vector3(0.46, 4.80, 0.46), Vector3.ZERO, "timber_beam_dark", 2.2, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(arch, "ArchCrossbeam", Vector3(0.0, 4.65, 0.0), Vector3(8.80, 0.48, 0.56), Vector3.ZERO, "timber_beam_dark", 2.4, Color.WHITE, LAYER_SOLID, true)
	_mats.add_sloped_roof(arch, "ArchCanopyRoof", Vector3(0.0, 4.92, 0.0), 9.20, 1.30, 0.72, 0.0, "roof_terracotta", 2.2, Color.WHITE, true, false, "timber_beam_dark", true)
	var c_al: int = arch.get_child_count()
	R27Props3D.add_3d_lantern(arch, _mats, "PassCenterLantern", Vector3(0.0, 4.02, 0.0), 0.46, 0.56, 1.60, true)
	for ci in range(c_al, arch.get_child_count()):
		_rename_child_meshes_prefix(arch.get_child(ci), "Lantern_")
	var c_ab: int = arch.get_child_count()
	R30Kit.add_pennant_banner(arch, _mats, "PassBanner_W", Vector3(-3.45, 2.75, 0.34), 0.72, 1.48, 0.0, "teal_festival", true)
	R30Kit.add_pennant_banner(arch, _mats, "PassBanner_E", Vector3( 3.45, 2.75, 0.34), 0.72, 1.48, 0.0, "teal_festival", true)
	for ci in range(c_ab, arch.get_child_count()):
		_rename_child_meshes_prefix(arch.get_child(ci), "Banner_")

	var pl: OmniLight3D = OmniLight3D.new()
	pl.name = "NorthPassLanternLight"
	pl.position = Vector3(0.0, 4.10, 0.45)
	pl.light_color = Color("#FFD288")
	pl.light_energy = 1.65
	pl.omni_range = 14.0
	pl.shadow_enabled = false
	arch.add_child(pl)
	_register_light(pl, true, 0.07, 2.4)
	_record_audit("north_pass_post_w", "landmark", Vector3(-3.85, PASS_Y, -284.0), Vector3(0.5, 4.8, 0.5), PASS_Y, arch)
	_record_audit("north_pass_post_e", "landmark", Vector3(3.85, PASS_Y, -284.0), Vector3(0.5, 4.8, 0.5), PASS_Y, arch)

	# Continuous Perimeter Guardrails & Boundary Rock Barriers (ZERO fall-off anywhere!)
	# 1) Southern coast fences
	_add_split_rail_fence(g, "CoastFence_W", Vector3(-86.5, BASE_Y, -153.8), Vector3(-6.0, BASE_Y, -153.8))
	_add_split_rail_fence(g, "CoastFence_ME", Vector3(6.0, BASE_Y, -153.8), Vector3(46.8, BASE_Y, -153.8))
	_add_split_rail_fence(g, "CoastFence_VistaLip", Vector3(53.15, BASE_Y, -153.8), Vector3(53.80, BASE_Y, -153.8))
	_add_split_rail_fence(g, "CoastFence_E", Vector3(64.8, BASE_Y, -153.8), Vector3(86.5, BASE_Y, -153.8))
	# 2) Outer West (-86.8) and East (+86.8) plateau perimeter fences
	_add_split_rail_fence(g, "WestEdgeFence_S", Vector3(-86.8, BASE_Y, -183.6), Vector3(-86.8, BASE_Y, -153.8))
	_add_split_rail_fence(g, "WestEdgeFence_T1", Vector3(-85.4, WHEAT_T1_Y, -215.6), Vector3(-85.4, WHEAT_T1_Y, -184.4))
	_add_split_rail_fence(g, "WestEdgeFence_T2", Vector3(-85.4, WHEAT_T2_Y, -247.6), Vector3(-85.4, WHEAT_T2_Y, -216.4))
	_add_split_rail_fence(g, "EastEdgeFence_Main", Vector3(86.8, BASE_Y, -245.5), Vector3(86.8, BASE_Y, -153.8))
	_add_split_rail_fence(g, "EastEdgeFence_Spring", Vector3(86.8, 11.60, -288.5), Vector3(86.8, 11.60, -246.5))
	# 3) Ruins side rim fences & North edge fences / boulders
	_add_split_rail_fence(g, "RuinsEdgeFence_W", Vector3(-33.4, RUINS_Y, -275.5), Vector3(-33.4, RUINS_Y, -236.5))
	_add_split_rail_fence(g, "RuinsEdgeFence_E", Vector3( 33.4, RUINS_Y, -275.5), Vector3( 33.4, RUINS_Y, -236.5))
	_add_split_rail_fence(g, "NorthPassEndRail", Vector3(-8.0, PASS_Y, -288.2), Vector3(8.0, PASS_Y, -288.2))
	_add_outskirts_boulder(g, "PassBarrierBoulder_W", Vector3(-5.8, PASS_Y - 0.15, -288.6), Vector3(1.1, 1.0, 1.0), 25.0, true, PASS_Y + 0.1, PASS_Y)
	_add_outskirts_boulder(g, "PassBarrierBoulder_E", Vector3( 5.8, PASS_Y - 0.15, -288.6), Vector3(1.1, 1.0, 1.0), -30.0, false, PASS_Y + 0.1, PASS_Y)


# ---------------------------------------------------------------------------
# D. 28 Well-Spaced R28 3D Trees + ~3,200 3D Wheat Stalks + ~2,800 3D Grass/Flowers
# ---------------------------------------------------------------------------
func _build_outskirts_foliage_and_trees() -> void:
	var g: Node3D = _make_group("Outskirts_FoliageAndTrees")

	# 28 carefully spaced trees (>= 6.0m clear of highway, camp, brook bridge, vista, chests, and all 9 monster loops!)
	var tree_specs: Array[Array] = [
		# East Brook Woods - West Bank
		["pine_tall",    Vector3(30.5, BASE_Y, -162.0), 1.12,  18.0, Color(0.95, 1.00, 0.94)],
		["oak_organic",  Vector3(37.5, BASE_Y, -160.5), 1.08, -42.0, Color(0.96, 1.02, 0.90)],
		["pine_cluster", Vector3(33.5, BASE_Y, -172.0), 1.06,  64.0, Color(0.94, 0.99, 0.92)],
		["cypress",      Vector3(42.5, BASE_Y, -175.5), 1.15,  12.0, Color(0.92, 0.98, 0.92)],
		["oak_organic",  Vector3(28.0, BASE_Y, -216.0), 1.10, 118.0, Color(1.00, 0.98, 0.88)],
		["pine_tall",    Vector3(39.5, BASE_Y, -220.0), 1.18, -75.0, Color(0.95, 1.00, 0.94)],
		["pine_cluster", Vector3(24.5, BASE_Y, -228.5), 1.04,  34.0, Color(0.94, 1.00, 0.92)],
		["pine_tall",    Vector3(41.0, BASE_Y, -234.0), 1.14, 145.0, Color(0.96, 1.00, 0.94)],
		# East Brook Woods - East Bank
		["pine_tall",    Vector3(72.0, BASE_Y, -160.5), 1.16, -28.0, Color(0.94, 0.99, 0.92)],
		["oak_organic",  Vector3(81.0, BASE_Y, -166.0), 1.12,  82.0, Color(0.98, 1.00, 0.90)],
		["pine_cluster", Vector3(62.5, BASE_Y, -175.0), 1.05, -110.0, Color(0.94, 1.00, 0.92)],
		["pine_tall",    Vector3(76.5, BASE_Y, -178.0), 1.20,  46.0, Color(0.95, 1.00, 0.94)],
		["cypress",      Vector3(83.0, BASE_Y, -189.0), 1.14,  15.0, Color(0.92, 0.98, 0.92)],
		["oak_organic",  Vector3(66.0, BASE_Y, -188.5), 1.08, -64.0, Color(1.02, 0.98, 0.88)],
		["pine_tall",    Vector3(82.0, BASE_Y, -206.0), 1.16, 130.0, Color(0.95, 1.00, 0.94)],
		["pine_cluster", Vector3(83.0, BASE_Y, -224.0), 1.10, -45.0, Color(0.94, 0.99, 0.92)],
		["pine_tall",    Vector3(61.0, BASE_Y, -236.0), 1.18,  92.0, Color(0.95, 1.00, 0.94)],
		["oak_organic",  Vector3(76.5, BASE_Y, -238.0), 1.12,  24.0, Color(0.98, 1.00, 0.90)],
		["pine_tall",    Vector3(67.0, 11.60, -255.0),  1.15, -35.0, Color(0.95, 1.00, 0.94)],
		["pine_cluster", Vector3(45.0, 11.60, -254.0),  1.10,  72.0, Color(0.94, 1.00, 0.92)],
		# West Outskirts & Ruins Flanking Woods
		["oak_organic",  Vector3(-32.0, BASE_Y, -161.0), 1.10,  54.0, Color(1.00, 0.98, 0.88)],
		["pine_tall",    Vector3(-47.0, BASE_Y, -159.0), 1.15, -18.0, Color(0.95, 1.00, 0.94)],
		["pine_cluster", Vector3(-68.0, BASE_Y, -159.5), 1.08, 112.0, Color(0.94, 1.00, 0.92)],
		["oak_organic",  Vector3(-81.0, BASE_Y, -168.0), 1.14, -78.0, Color(0.98, 1.00, 0.90)],
		["cypress",      Vector3(-29.5, RUINS_Y, -246.0), 1.16, 20.0, Color(0.92, 0.98, 0.92)],
		["cypress",      Vector3( 29.5, RUINS_Y, -246.0), 1.16, -20.0, Color(0.92, 0.98, 0.92)],
		["pine_tall",    Vector3(-29.5, RUINS_Y, -267.0), 1.14, 65.0, Color(0.94, 0.99, 0.92)],
		["pine_tall",    Vector3( 29.5, RUINS_Y, -267.0), 1.14, -65.0, Color(0.94, 0.99, 0.92)],
		# NW Meadow Ridge behind Upper Wheat Terrace (blends NW ridge naturally into meadow & pines!)
		["pine_tall",    Vector3(-74.0, 12.60, -256.5), 1.16, 22.0, Color(0.94, 0.99, 0.92)],
		["oak_organic",  Vector3(-56.0, 12.60, -258.0), 1.12, -48.0, Color(0.98, 1.00, 0.90)],
		["pine_cluster", Vector3(-43.0, 12.60, -263.0), 1.10, 78.0, Color(0.94, 1.00, 0.92)],
		["pine_tall",    Vector3(-68.0, 12.60, -271.5), 1.18, -15.0, Color(0.95, 1.00, 0.94)],
		["oak_organic",  Vector3(-50.0, 12.60, -274.5), 1.08, 112.0, Color(0.98, 1.00, 0.90)],
		# North Pass Alpine Canyon Pines flanking the frontier gateway
		["pine_tall",    Vector3(-15.5, PASS_Y + 2.08, -279.0), 1.16, -28.0, Color(0.93, 0.98, 0.92)],
		["pine_cluster", Vector3(-14.5, PASS_Y + 2.08, -287.5), 1.12, 54.0, Color(0.94, 0.99, 0.92)],
		["cypress",      Vector3(-27.5, PASS_Y, -284.5), 1.18, 18.0, Color(0.92, 0.98, 0.92)],
		["pine_tall",    Vector3( 15.5, PASS_Y + 2.08, -279.0), 1.16, 28.0, Color(0.93, 0.98, 0.92)],
		["pine_cluster", Vector3( 14.5, PASS_Y + 2.08, -287.5), 1.12, -54.0, Color(0.94, 0.99, 0.92)],
		["cypress",      Vector3( 27.5, PASS_Y, -284.5), 1.18, -18.0, Color(0.92, 0.98, 0.92)],
	]
	for ti in range(tree_specs.size()):
		var ts: Array = tree_specs[ti]
		var kind: String = str(ts[0])
		var tp: Vector3 = ts[1] as Vector3
		var sc: float = float(ts[2])
		var yaw: float = float(ts[3])
		var tint: Color = ts[4] as Color
		var tn: Node3D
		if kind == "pine_tall":
			tn = R28Trees.add_3d_pine_tall(g, _mats, "OutskirtsTree_%d" % ti, tp, sc, yaw, tint)
		elif kind == "pine_cluster":
			tn = R28Trees.add_3d_pine_cluster(g, _mats, "OutskirtsTree_%d" % ti, tp, sc, yaw, tint)
		elif kind == "cypress":
			tn = R28Trees.add_3d_cypress(g, _mats, "OutskirtsTree_%d" % ti, tp, sc, yaw, tint)
		else:
			tn = R28Trees.add_3d_oak_organic(g, _mats, "OutskirtsTree_%d" % ti, tp, sc, yaw, tint)
		_upgrade_foliage_to_r29_low_sway(tn)
		_record_audit("outskirts_tree_%d" % ti, "tree", tp, Vector3(1.2, 5.0, 1.2), tp.y, tn)
	_tree_count = tree_specs.size()

	# Build ~3,200 chunked 3D swaying golden wheat stalks strictly inside wheat beds
	_build_outskirts_wheat_multimesh(g)

	# Build ~2,800 chunked 3D meadow grass & wildflower tufts
	_build_outskirts_grass_multimesh(g)


func _is_wheat_spot_excluded(x: float, z: float) -> bool:
	if z > -163.0 or x > -38.5:
		return true
	# Keep ramps, retaining walls, mill pad, miller & wheat chest clear
	if z >= -204.2 and z <= -195.8 and x >= -38.5:
		return true
	if z >= -233.6 and z <= -225.4 and x >= -52.5 and x <= -41.5:
		return true
	if Vector2(x, z).distance_to(Vector2(-58.0, -208.0)) < 5.6:
		return true
	if Vector2(x, z).distance_to(Vector2(-52.0, -203.0)) < 2.2:
		return true
	if Vector2(x, z).distance_to(Vector2(-65.5, -206.0)) < 2.0:
		return true
	if absf(x + 51.0) < 1.2 and z <= -215.5:
		return true
	if absf(z + 216.0) < 1.2 and x <= -50.5:
		return true
	if absf(z + 184.0) < 1.2:
		return true
	return false


func _build_outskirts_wheat_multimesh(parent: Node3D) -> void:
	var tr_cfg: Dictionary = _contract.get("terrain_relief", {}) as Dictionary
	var target_wheat: int = clampi(int(tr_cfg.get("outskirts_wheat_tufts", 3200)), 2800, 3600)

	var beds: Array[Dictionary] = [
		{"x0": -83.5, "x1": -42.0, "z0": -181.5, "z1": -164.8, "y": BASE_Y, "w": 0.22},
		{"x0": -83.5, "x1": -39.5, "z0": -213.8, "z1": -186.2, "y": WHEAT_T1_Y, "w": 0.44},
		{"x0": -49.5, "x1": -39.5, "z0": -245.5, "z1": -217.0, "y": WHEAT_T1_Y, "w": 0.12},
		{"x0": -83.5, "x1": -53.2, "z0": -245.5, "z1": -218.2, "y": WHEAT_T2_Y, "w": 0.22},
	]
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 340911

	var xfs: Array[Transform3D] = []
	var customs: Array[Color] = []
	for bed in beds:
		var quota: int = int(round(float(target_wheat) * float(bed["w"])))
		var placed: int = 0
		var tries: int = 0
		while placed < quota and tries < quota * 6:
			tries += 1
			var wx: float = rng.randf_range(float(bed["x0"]), float(bed["x1"]))
			var wz: float = rng.randf_range(float(bed["z0"]), float(bed["z1"]))
			if _is_wheat_spot_excluded(wx, wz):
				continue
			# Plant in organic agricultural furrows along X
			var furrow_z: float = snappedf(wz, 0.85) + rng.randf_range(-0.18, 0.18)
			if _is_wheat_spot_excluded(wx, furrow_z):
				continue
			var wy: float = float(bed["y"])
			var sxz: float = rng.randf_range(0.90, 1.24)
			var sy: float = rng.randf_range(0.86, 1.18)
			var b: Basis = Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis(Vector3.RIGHT, deg_to_rad(rng.randf_range(-5.0, 5.0)))
			b = b.scaled(Vector3(sxz, sy, sxz))
			xfs.append(Transform3D(b, Vector3(wx, wy, furrow_z)))
			customs.append(Color(rng.randf(), rng.randf(), 0.0, rng.randf()))
			placed += 1

	var wheat_mesh: ArrayMesh = _build_wheat_clump_mesh()
	var wheat_mat: Material = _resolve_wheat_material()
	_spawn_chunked_multimeshes(parent, "R34_OutskirtsWheat3D_MMI", wheat_mesh, wheat_mat, xfs, customs, 26.0, 62.0)
	_wheat_tuft_count = xfs.size()


func _build_wheat_clump_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var angles: Array[float] = [0.0, 120.0, 240.0]
	var heights: Array[float] = [0.80, 0.74, 0.86]
	var leans: Array[float] = [0.16, 0.19, 0.14]
	var t_steps: Array[float] = [0.0, 0.56, 0.84, 1.0]
	var w_steps: Array[float] = [0.042, 0.032, 0.068, 0.0]

	for bi in range(3):
		var a_rad: float = deg_to_rad(angles[bi])
		var dx: float = cos(a_rad)
		var dz: float = sin(a_rad)
		var tx: float = -dz
		var tz: float = dx
		var bh: float = heights[bi]
		var lean: float = leans[bi]
		for si in range(t_steps.size() - 1):
			var t0: float = t_steps[si]
			var t1: float = t_steps[si + 1]
			var w0: float = w_steps[si]
			var w1: float = w_steps[si + 1]
			var y0: float = lerpf(-0.02, bh, t0)
			var y1: float = lerpf(-0.02, bh, t1)
			var off0: float = 0.04 + lean * (t0 * t0)
			var off1: float = 0.04 + lean * (t1 * t1)
			var c0: Vector3 = Vector3(dx * off0, y0, dz * off0)
			var c1: Vector3 = Vector3(dx * off1, y1, dz * off1)
			var nrm: Vector3 = Vector3(dx * 0.22, 0.96, dz * 0.22).normalized()
			var l0: Vector3 = c0 - Vector3(tx * w0, 0.0, tz * w0)
			var r0: Vector3 = c0 + Vector3(tx * w0, 0.0, tz * w0)
			var col0: Color = Color(t0, t0, t0, 1.0)
			var col1: Color = Color(t1, t1, t1, 1.0)
			if si == t_steps.size() - 2:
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


func _resolve_wheat_material() -> Material:
	if _mats != null and _mats.has_method("get_wheat_blades_3d_mat"):
		var m: Variant = _mats.call("get_wheat_blades_3d_mat")
		if m is Material:
			return m as Material
	var std: StandardMaterial3D = StandardMaterial3D.new()
	std.cull_mode = BaseMaterial3D.CULL_DISABLED
	std.roughness = 0.85
	std.metallic = 0.0
	std.metallic_specular = 0.06
	std.albedo_color = Color(0.92, 0.72, 0.24)
	return std


func _is_outskirts_grass_excluded(x: float, z: float) -> bool:
	if absf(x) <= 4.10 and z >= -236.5:
		return true
	if absf(x) <= 13.0 and z >= -236.5 and z <= -221.5:
		return true
	if x >= 11.0 and x <= 27.5 and z >= -183.0 and z <= -163.0:
		return true
	if x >= -24.5 and x <= -11.5 and z >= -178.0 and z <= -163.5:
		return true
	if absf(x - _brook_cx(z)) < 3.15 and z >= -247.0:
		return true
	if x >= 44.0 and x <= 66.0 and z >= -165.0 and z <= -149.5:
		return true
	if x >= 44.0 and x <= 60.0 and z >= -199.0 and z <= -193.0:
		return true
	if x >= -38.5 and x <= -26.5 and z >= -204.0 and z <= -196.0:
		return true
	if absf(x) <= 24.5 and z >= -268.5 and z <= -235.5:
		return true
	return false


func _build_outskirts_grass_multimesh(parent: Node3D) -> void:
	var tr_cfg: Dictionary = _contract.get("terrain_relief", {}) as Dictionary
	var total_tufts: int = clampi(int(tr_cfg.get("outskirts_grass_tufts", 2800)) + 320, 2600, 3200)
	var target_flowers: int = int(round(float(total_tufts) * 0.20))
	var target_grass: int = total_tufts - target_flowers

	var zones: Array[Dictionary] = [
		{"x0":  5.0, "x1": 46.5, "z0": -234.0, "z1": -155.5, "y": BASE_Y, "w": 0.30},
		{"x0": 56.5, "x1": 85.0, "z0": -244.0, "z1": -165.0, "y": BASE_Y, "w": 0.24},
		{"x0": -35.0, "x1": -5.0, "z0": -222.0, "z1": -155.5, "y": BASE_Y, "w": 0.20},
		{"x0": -83.0, "x1": -36.5, "z0": -280.0, "z1": -250.5, "y": 12.60, "w": 0.11},
		{"x0": -33.0, "x1": -24.8, "z0": -274.5, "z1": -237.5, "y": RUINS_Y, "w": 0.05},
		{"x0":  24.8, "x1":  33.0, "z0": -274.5, "z1": -237.5, "y": RUINS_Y, "w": 0.05},
		{"x0": -23.0, "x1":  23.0, "z0": -274.8, "z1": -268.8, "y": RUINS_Y, "w": 0.05},
	]

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 340922
	var flower_palette: Array[Color] = [
		Color(0.98, 0.95, 0.85, 1.0),
		Color(0.99, 0.82, 0.26, 1.0),
		Color(0.48, 0.76, 0.98, 1.0),
		Color(0.96, 0.66, 0.75, 1.0),
	]

	var grass_xfs: Array[Transform3D] = []
	var grass_customs: Array[Color] = []
	var flower_xfs: Array[Transform3D] = []
	var flower_customs: Array[Color] = []

	for z_d in zones:
		var qg: int = int(round(float(target_grass) * float(z_d["w"])))
		var qf: int = int(round(float(target_flowers) * float(z_d["w"])))
		var placed_g: int = 0
		var tries_g: int = 0
		while placed_g < qg and tries_g < qg * 6:
			tries_g += 1
			var gx: float = rng.randf_range(float(z_d["x0"]), float(z_d["x1"]))
			var gz: float = rng.randf_range(float(z_d["z0"]), float(z_d["z1"]))
			if _is_outskirts_grass_excluded(gx, gz):
				continue
			var b: Basis = Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis(Vector3.RIGHT, deg_to_rad(rng.randf_range(-8.0, 8.0)))
			b = b.scaled(Vector3(rng.randf_range(0.90, 1.24), rng.randf_range(0.86, 1.20), rng.randf_range(0.90, 1.24)))
			grass_xfs.append(Transform3D(b, Vector3(gx, float(z_d["y"]), gz)))
			grass_customs.append(Color(rng.randf(), 0.0, 0.0, rng.randf()))
			placed_g += 1

		var placed_f: int = 0
		var tries_f: int = 0
		while placed_f < qf and tries_f < qf * 6:
			tries_f += 1
			var fx: float = rng.randf_range(float(z_d["x0"]), float(z_d["x1"]))
			var fz: float = rng.randf_range(float(z_d["z0"]), float(z_d["z1"]))
			if _is_outskirts_grass_excluded(fx, fz):
				continue
			var fc: Color = flower_palette[rng.randi() % flower_palette.size()]
			var bf: Basis = Basis(Vector3.UP, rng.randf_range(0.0, TAU))
			bf = bf.scaled(Vector3(rng.randf_range(0.90, 1.22), rng.randf_range(0.86, 1.18), rng.randf_range(0.90, 1.22)))
			flower_xfs.append(Transform3D(bf, Vector3(fx, float(z_d["y"]), fz)))
			flower_customs.append(Color(fc.r, fc.g, fc.b, rng.randf()))
			placed_f += 1

	var g_mesh: ArrayMesh = _build_grass_tuft_mesh()
	var f_mesh: ArrayMesh = _build_wildflower_tuft_mesh()
	var g_mat: Material = _mats.get_grass_blades_3d_mat(false) if _mats.has_method("get_grass_blades_3d_mat") else _resolve_wheat_material()
	var f_mat: Material = _mats.get_grass_blades_3d_mat(true) if _mats.has_method("get_grass_blades_3d_mat") else _resolve_wheat_material()
	_spawn_chunked_multimeshes(parent, "R34_OutskirtsGrass3D_MMI", g_mesh, g_mat, grass_xfs, grass_customs, 32.0, 48.0)
	_spawn_chunked_multimeshes(parent, "R34_OutskirtsFlowers3D_MMI", f_mesh, f_mat, flower_xfs, flower_customs, 32.0, 48.0)
	_grass_tuft_count = grass_xfs.size()
	_flower_tuft_count = flower_xfs.size()


func _build_grass_tuft_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blade_angles: Array[float] = [0.0, 120.0, 240.0]
	var blade_leans: Array[float] = [0.125, 0.145, 0.115]
	var blade_heights: Array[float] = [0.36, 0.33, 0.39]
	var base_half_w: float = 0.088
	var t_steps: Array[float] = [0.0, 0.46, 1.0]
	for bi in range(3):
		var a_rad: float = deg_to_rad(blade_angles[bi])
		var dx: float = cos(a_rad)
		var dz: float = sin(a_rad)
		var tx: float = -dz
		var tz: float = dx
		for si in range(2):
			var t0: float = t_steps[si]
			var t1: float = t_steps[si + 1]
			var w0: float = base_half_w * (1.0 - t0 * 0.78)
			var w1: float = 0.0 if si == 1 else base_half_w * (1.0 - t1 * 0.78)
			var c0: Vector3 = Vector3(dx * (0.042 + blade_leans[bi] * t0 * t0), lerpf(-0.015, blade_heights[bi], t0), dz * (0.042 + blade_leans[bi] * t0 * t0))
			var c1: Vector3 = Vector3(dx * (0.042 + blade_leans[bi] * t1 * t1), lerpf(-0.015, blade_heights[bi], t1), dz * (0.042 + blade_leans[bi] * t1 * t1))
			var nrm: Vector3 = Vector3(dx * 0.22, 0.96, dz * 0.22).normalized()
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


func _build_wildflower_tuft_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for li in range(3):
		var a_rad: float = deg_to_rad(float(li) * 120.0 + 18.0)
		var dx: float = cos(a_rad)
		var dz: float = sin(a_rad)
		var tx: float = -dz
		var tz: float = dx
		var nrm: Vector3 = Vector3(dx * 0.28, 0.94, dz * 0.28).normalized()
		var p_base: Vector3 = Vector3(dx * 0.01, -0.01, dz * 0.01)
		var p_ml: Vector3 = Vector3(dx * 0.085 - tx * 0.050, 0.082, dz * 0.085 - tz * 0.050)
		var p_mr: Vector3 = Vector3(dx * 0.085 + tx * 0.050, 0.082, dz * 0.085 + tz * 0.050)
		var p_tip: Vector3 = Vector3(dx * 0.16, 0.13, dz * 0.16)
		st.set_normal(nrm); st.set_color(Color(0, 0, 0, 1)); st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(p_base)
		st.set_normal(nrm); st.set_color(Color(0.26, 0.26, 0.26, 1)); st.set_uv(Vector2(0.0, 0.5)); st.add_vertex(p_ml)
		st.set_normal(nrm); st.set_color(Color(0.42, 0.42, 0.42, 1)); st.set_uv(Vector2(0.5, 0.85)); st.add_vertex(p_tip)
		st.set_normal(nrm); st.set_color(Color(0, 0, 0, 1)); st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(p_base)
		st.set_normal(nrm); st.set_color(Color(0.42, 0.42, 0.42, 1)); st.set_uv(Vector2(0.5, 0.85)); st.add_vertex(p_tip)
		st.set_normal(nrm); st.set_color(Color(0.26, 0.26, 0.26, 1)); st.set_uv(Vector2(1.0, 0.5)); st.add_vertex(p_mr)
	for ss: Array in [[45.0, 0.29, 0.075], [170.0, 0.25, 0.085], [285.0, 0.31, 0.068]]:
		var a_r: float = deg_to_rad(float(ss[0]))
		var dx: float = cos(a_r)
		var dz: float = sin(a_r)
		var tx: float = -dz
		var tz: float = dx
		var top_c: Vector3 = Vector3(dx * float(ss[2]), float(ss[1]), dz * float(ss[2]))
		var stem_n: Vector3 = Vector3(dx * 0.20, 0.96, dz * 0.20).normalized()
		st.set_normal(stem_n); st.set_color(Color(0, 0, 0, 1)); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(Vector3(-tx * 0.017, 0.0, -tz * 0.017))
		st.set_normal(stem_n); st.set_color(Color(0.46, 0.46, 0.46, 1)); st.set_uv(Vector2(0.5, 0.8)); st.add_vertex(top_c + Vector3(0.0, 0.008, 0.0))
		st.set_normal(stem_n); st.set_color(Color(0, 0, 0, 1)); st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(Vector3(tx * 0.017, 0.0, tz * 0.017))
		for pi in range(3):
			var pa0: float = a_r + float(pi) * (TAU / 3.0)
			st.set_normal(Vector3.UP); st.set_color(Color(0.84, 0.84, 0.84, 1)); st.set_uv(Vector2(0.5, 0.88)); st.add_vertex(top_c + Vector3(0.0, -0.006, 0.0))
			st.set_normal(Vector3.UP); st.set_color(Color(1, 1, 1, 1)); st.set_uv(Vector2(0.2, 1.0)); st.add_vertex(top_c + Vector3(cos(pa0 - 0.46) * 0.074, 0.022, sin(pa0 - 0.46) * 0.074))
			st.set_normal(Vector3.UP); st.set_color(Color(1, 1, 1, 1)); st.set_uv(Vector2(0.8, 1.0)); st.add_vertex(top_c + Vector3(cos(pa0 + 0.46) * 0.074, 0.022, sin(pa0 + 0.46) * 0.074))
	return st.commit()


func _spawn_chunked_multimeshes(
	parent: Node3D, base_name: String, mesh: ArrayMesh, mat: Material,
	xfs: Array[Transform3D], customs: Array[Color], cell_size_m: float, fade_end_m: float
) -> void:
	if xfs.is_empty() or mesh == null:
		return
	var mm_mesh: ArrayMesh = mesh.duplicate() as ArrayMesh
	if mat != null and mm_mesh.get_surface_count() > 0:
		mm_mesh.surface_set_material(0, mat)

	var cells: Dictionary = {}
	for i in range(xfs.size()):
		var xf: Transform3D = xfs[i]
		var p: Vector3 = xf.origin
		var key: String = "%d,%d" % [int(floor(p.x / cell_size_m)), int(floor(p.z / cell_size_m))]
		if not cells.has(key):
			cells[key] = {"xfs": [] as Array[Transform3D], "cust": [] as Array[Color], "min": p, "max": p}
		var cd: Dictionary = cells[key] as Dictionary
		(cd["xfs"] as Array[Transform3D]).append(xf)
		(cd["cust"] as Array[Color]).append(customs[i])
		cd["min"] = (cd["min"] as Vector3).min(p)
		cd["max"] = (cd["max"] as Vector3).max(p)

	var keys: Array = cells.keys()
	keys.sort()
	var chunk_idx: int = 0
	for k_v in keys:
		var cd: Dictionary = cells[k_v] as Dictionary
		var cxfs: Array[Transform3D] = cd["xfs"] as Array[Transform3D]
		var ccust: Array[Color] = cd["cust"] as Array[Color]
		if cxfs.is_empty():
			continue
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = false
		mm.use_custom_data = true
		mm.instance_count = cxfs.size()
		mm.mesh = mm_mesh
		for ci in range(cxfs.size()):
			mm.set_instance_transform(ci, cxfs[ci])
			mm.set_instance_custom_data(ci, ccust[ci])
		var cell_aabb: AABB = AABB((cd["min"] as Vector3) - Vector3(0.5, 0.1, 0.5), ((cd["max"] as Vector3) - (cd["min"] as Vector3)) + Vector3(1.0, 1.0, 1.0))
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = "%s_%d" % [base_name, chunk_idx]
		mmi.multimesh = mm
		mmi.custom_aabb = cell_aabb
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		mmi.visibility_range_end = fade_end_m + cell_aabb.size.length() * 0.5 + 3.0
		mmi.visibility_range_end_margin = 3.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		parent.add_child(mmi)
		_mats.mark_no_batch(mmi)
		_foliage_chunks.append(mmi)
		chunk_idx += 1


# ---------------------------------------------------------------------------
# E. 3 Outskirts Interactive Hinged Treasure Chests (Matching R32 Schema)
# ---------------------------------------------------------------------------
func _build_outskirts_treasure_chests() -> void:
	var g: Node3D = _make_group("Outskirts_TreasureChests")
	var specs: Array[Dictionary] = [
		{
			"id": "chest_outskirts_wheat_mill", "name_zh": "麦田风车磨坊宝箱",
			"pos": Vector3(-65.5, WHEAT_T1_Y, -206.0), "yaw": 45.0,
			"gold": 180, "item_id": "wheat_amulet", "item_name": "晨风麦穗护符",
		},
		{
			"id": "chest_outskirts_brook_glade", "name_zh": "翠溪林间宝箱",
			"pos": Vector3(71.0, BASE_Y, -218.0), "yaw": -135.0,
			"gold": 200, "item_id": "brook_elixir", "item_name": "翠溪治愈圣水",
		},
		{
			"id": "chest_outskirts_ancient_ruins", "name_zh": "古代风蚀遗迹宝箱",
			"pos": Vector3(22.5, RUINS_Y, -262.0), "yaw": -90.0,
			"gold": 300, "item_id": "ancient_bell_shard", "item_name": "古风铃遗迹残片",
		},
	]

	var gold_pile_mat: ShaderMaterial = _mats.get_world_mat("plaster_warm_ochre", Vector2.ONE, Color(1.38, 1.12, 0.34), false, false, 1.45, Color(1.0, 0.84, 0.22))
	var ruby_gem_mat: ShaderMaterial = _mats.get_world_mat("plaster_warm_ochre", Vector2.ONE, Color(1.30, 0.22, 0.30), false, false, 1.65, Color(1.0, 0.20, 0.32))
	var sparkle_mat: ShaderMaterial = _mats.get_world_mat("plaster_warm_ochre", Vector2.ONE, Color(1.45, 1.28, 0.55), false, false, 1.90, Color(1.0, 0.92, 0.45))

	for si in range(specs.size()):
		var sp: Dictionary = specs[si]
		var cid: String = str(sp["id"])
		var cname: String = str(sp["name_zh"])
		var cpos: Vector3 = sp["pos"] as Vector3

		var root: Node3D = Node3D.new()
		root.name = cid
		root.position = cpos
		root.rotation_degrees.y = float(sp["yaw"])
		g.add_child(root)
		_mats.mark_no_batch(root)

		_mats.add_solid_prop_box(root, "ChestBase", Vector3(0.0, 0.17, 0.0), Vector3(0.96, 0.34, 0.62), Vector3.ZERO, "wood_oak_furniture", 1.2, Color(0.84, 0.62, 0.40), LAYER_SOLID, false)
		for bx: float in [-0.36, 0.36]:
			_mats.add_solid_prop_box(root, "BrassBand_%.2f" % bx, Vector3(bx, 0.20, 0.0), Vector3(0.08, 0.34, 0.66), Vector3.ZERO, "plaster_warm_ochre", 0.6, Color(1.28, 1.04, 0.42), LAYER_SOLID, false)
		_mats.add_solid_prop_box(root, "BrassLock", Vector3(0.0, 0.28, 0.33), Vector3(0.16, 0.16, 0.05), Vector3.ZERO, "plaster_warm_ochre", 0.5, Color(1.32, 1.08, 0.46), LAYER_SOLID, false)

		var lid_piv: Node3D = Node3D.new()
		lid_piv.name = "LidPivot"
		lid_piv.position = Vector3(0.0, 0.37, -0.31)
		root.add_child(lid_piv)
		_mats.mark_no_batch(lid_piv)

		var lid_mi: MeshInstance3D = MeshInstance3D.new()
		lid_mi.name = "ChestLid"
		lid_mi.mesh = _mats.make_box_mesh(Vector3(0.98, 0.22, 0.64), "wood_oak_furniture", 1.2, Color(0.90, 0.68, 0.44))
		lid_mi.position = Vector3(0.0, 0.11, 0.31)
		lid_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		lid_piv.add_child(lid_mi)

		for lbx: float in [-0.36, 0.36]:
			var band_mi: MeshInstance3D = MeshInstance3D.new()
			band_mi.name = "LidBrass_%.2f" % lbx
			band_mi.mesh = _mats.make_box_mesh(Vector3(0.08, 0.22, 0.68), "plaster_warm_ochre", 0.6, Color(1.28, 1.04, 0.42))
			band_mi.position = Vector3(lbx, 0.14, 0.31)
			lid_piv.add_child(band_mi)

		var gold_int: Node3D = Node3D.new()
		gold_int.name = "GoldInterior"
		gold_int.visible = false
		root.add_child(gold_int)
		for gp_spec: Array in [
			["GoldCoinBed", Vector3(0.0, 0.452, 0.0), Vector3(0.74, 0.06, 0.38), Vector3.ZERO, false],
			["RubyGem", Vector3(0.0, 0.54, 0.02), Vector3(0.12, 0.12, 0.12), Vector3(22.0, 35.0, 14.0), true],
		]:
			var g_mi: MeshInstance3D = MeshInstance3D.new()
			g_mi.name = str(gp_spec[0])
			g_mi.mesh = _mats._build_uv_box_mesh(gp_spec[2] as Vector3, 0.5, 0.5, ruby_gem_mat if bool(gp_spec[4]) else gold_pile_mat)
			g_mi.position = gp_spec[1] as Vector3
			g_mi.rotation_degrees = gp_spec[3] as Vector3
			g_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			gold_int.add_child(g_mi)

		var gem_mi: MeshInstance3D = MeshInstance3D.new()
		gem_mi.name = "TreasureGem"
		gem_mi.mesh = _mats._build_uv_box_mesh(Vector3(0.20, 0.20, 0.20), 0.5, 0.5, gold_pile_mat)
		gem_mi.position = Vector3(0.0, 0.62, 0.0)
		gem_mi.rotation_degrees = Vector3(15.0, 45.0, 15.0)
		gem_mi.visible = false
		gem_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(gem_mi)

		var sparkles: Array[MeshInstance3D] = []
		for spi in range(4):
			var sp_mi: MeshInstance3D = MeshInstance3D.new()
			sp_mi.name = "Sparkle_%d" % spi
			sp_mi.mesh = _mats._build_uv_box_mesh(Vector3(0.075, 0.075, 0.075), 0.5, 0.5, sparkle_mat)
			sp_mi.rotation_degrees = Vector3(45.0, 45.0, 0.0)
			sp_mi.position = Vector3(0.0, 0.60, 0.0)
			sp_mi.visible = false
			sp_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(sp_mi)
			sparkles.append(sp_mi)

		var gl: OmniLight3D = OmniLight3D.new()
		gl.name = "ChestGlowLight"
		gl.position = Vector3(0.0, 0.72, 0.10)
		gl.light_color = Color("#FFE078")
		gl.light_energy = 0.72
		gl.omni_range = 3.8
		gl.shadow_enabled = false
		root.add_child(gl)
		_outskirts_lights.append(gl)

		var col_b: StaticBody3D = StaticBody3D.new()
		col_b.name = cid + "_Col"
		col_b.collision_layer = LAYER_SOLID
		col_b.collision_mask = 0
		var cs: CollisionShape3D = CollisionShape3D.new()
		cs.name = "CylCol"
		var cy: CylinderShape3D = CylinderShape3D.new()
		cy.radius = 0.62
		cy.height = 0.64
		cs.shape = cy
		cs.position = Vector3(0.0, 0.32, 0.0)
		col_b.add_child(cs)
		root.add_child(col_b)

		var entry: Dictionary = {
			"id": cid,
			"name_zh": cname,
			"pos": cpos,
			"space": "exterior",
			"floor_idx": 0,
			"attached_building_id": "",
			"attached_floor_idx": -99,
			"root_node": root,
			"reward_gold": int(sp["gold"]),
			"reward_item_id": str(sp["item_id"]),
			"reward_item_name": str(sp["item_name"]),
			"gold": int(sp["gold"]),
			"item": str(sp["item_name"]),
			"opened": false,
			"lid_pivot": lid_piv,
			"lid_node": lid_piv,
			"glow_light": gl,
			"glow_node": gl,
		}
		_treasure_chests.append(entry)
		_chest_by_id[cid] = entry
		_chest_anim_entries.append({
			"id": cid, "lid_pivot": lid_piv, "light": gl, "gem": gem_mi,
			"gold_interior": gold_int, "sparkles": sparkles,
			"cur_deg": 0.0, "target_deg": 0.0, "opened": false, "phase": float(si) * 0.7,
		})
		_record_audit("treasure_" + cid, "prop", cpos, Vector3(1.0, 0.62, 0.66), cpos.y, root)


func _reveal_chest_visuals(ae: Dictionary, snap_instant: bool) -> void:
	var raw_gem: Variant = ae.get("gem", null)
	if raw_gem != null and is_instance_valid(raw_gem):
		var gem: MeshInstance3D = raw_gem as MeshInstance3D
		gem.visible = true
		if snap_instant:
			gem.position.y = 0.62
	var raw_gold: Variant = ae.get("gold_interior", null)
	if raw_gold != null and is_instance_valid(raw_gold):
		var gold_int: Node3D = raw_gold as Node3D
		gold_int.visible = true
	var sparkles: Array = ae.get("sparkles", []) as Array
	for si in range(sparkles.size()):
		var raw_sp: Variant = sparkles[si]
		if raw_sp != null and is_instance_valid(raw_sp):
			var sp: MeshInstance3D = raw_sp as MeshInstance3D
			sp.visible = true
			if snap_instant:
				var ft: float = 0.18 + float(si) * 0.21
				var ph: float = float(si) * 1.57
				sp.position = Vector3(cos(ph) * 0.24, 0.52 + ft * 0.68, sin(ph) * 0.16)
				sp.scale = Vector3.ONE * (0.75 + 0.45 * sin(ft * PI))
	var raw_gl: Variant = ae.get("light", null)
	if raw_gl != null and is_instance_valid(raw_gl):
		var gl: OmniLight3D = raw_gl as OmniLight3D
		gl.light_energy = 3.20
		gl.omni_range = 6.5


# ---------------------------------------------------------------------------
# F. 5 Outskirts NPCs, Caravan Shop & 3 Interactive Anchors
# ---------------------------------------------------------------------------
func _register_outskirts_npcs_and_interactions() -> void:
	_shop_anchors = [
		{
			"id": "outskirts_caravan_shop",
			"name": "北郊行商驿站补给摊",
			"title": "北郊行商驿站补给摊 · 野外药水与口粮",
			"service": "item_shop",
			"shop_type": "item",
			"npc_id": "outskirts_caravan_master",
			"pos": Vector3(19.2, BASE_Y, -172.0),
			"yaw_deg": -135.0,
			"radius": 2.9,
			"label": "[E] 商队补给摊 · 购买野外药水与口粮",
			"prompt": "[E] 商队补给摊 · 购买野外药水与口粮",
		}
	]

	_npc_anchors = [
		{
			"id": "outskirts_bridge_guard", "char_key": "guard_rain",
			"name": "北桥哨所守卫 科林", "name_zh": "北桥哨所守卫 科林",
			"role": "跨海北桥哨兵", "service": "", "tier": "北郊",
			"pos": Vector3(4.8, BASE_Y, -157.5), "yaw_deg": -25.0,
			"shop_id": "", "dialogue_id": "outskirts_bridge_guard_talk",
			"lines": [
				"欢迎跨过北门四拱跨海石桥！这片商队驿站周边有哨所巡防，非常安全。",
				"但再往北边超过一八四米线就是魔物活跃区了：西边麦田坡地有绿芽史莱姆，东边松林溪谷出没着灰鬃野狼，最北古遗迹更有哨兵骷髅守卫！",
			],
		},
		{
			"id": "outskirts_caravan_master", "char_key": "merchant",
			"name": "北郊商队大掌柜 霍尔", "name_zh": "北郊商队大掌柜 霍尔",
			"role": "远行商队掌柜", "service": "item_shop", "tier": "北郊",
			"pos": Vector3(17.0, BASE_Y, -170.5), "yaw_deg": -135.0,
			"shop_id": "outskirts_caravan_shop", "dialogue_id": "outskirts_caravan_talk",
			"lines": [
				"北城门一开，我们商队的蓬车立刻沿着跨海石桥扎营到晨风北郊啦！",
				"我车上装满了刚运来的治疗草药、魔力以太与蜂蜜烤面包，往北探险前先补足行囊吧！",
			],
		},
		{
			"id": "outskirts_scout_bard", "char_key": "bard",
			"name": "远行游吟斥候 艾略特", "name_zh": "远行游吟斥候 艾略特",
			"role": "北郊斥候诗人", "service": "", "tier": "北郊",
			"pos": Vector3(-15.5, BASE_Y, -171.0), "yaw_deg": 35.0,
			"shop_id": "", "dialogue_id": "outskirts_scout_bard_talk",
			"lines": [
				"东边那座悬挑在悬崖上的风铃望远镜观景台，是整片北郊最适合回望晨风王都全景的地方！",
				"沿着中央石道一直向北走上石阶，还能看到在微风中低鸣的古代风蚀符文石碑与通往远方大陆的北方山口。",
			],
		},
		{
			"id": "outskirts_miller", "char_key": "patron_a",
			"name": "北郊风车磨坊主 格雷", "name_zh": "北郊风车磨坊主 格雷",
			"role": "麦田风车磨坊主", "service": "", "tier": "北郊",
			"pos": Vector3(-52.0, WHEAT_T1_Y, -203.0), "yaw_deg": 110.0,
			"shop_id": "", "dialogue_id": "outskirts_miller_talk",
			"lines": [
				"看着西坡三层金色麦浪随风起伏，磨坊的四片大帆又稳稳转动起来，这才是晨风北郊最美的风景！",
				"不过最近麦田外缘常溜进来几只绿芽史莱姆啃露水，顺着磨坊后边绕过去倒还能寻到一只旧宝箱呢。",
			],
		},
		{
			"id": "outskirts_ruin_scholar", "char_key": "clara",
			"name": "遗迹学者 薇拉", "name_zh": "遗迹学者 薇拉",
			"role": "古代遗迹考据学者", "service": "", "tier": "北郊",
			"pos": Vector3(-12.0, RUINS_Y, -238.5), "yaw_deg": 20.0,
			"shop_id": "", "dialogue_id": "outskirts_scholar_talk",
			"lines": [
				"请先留步！石环中央那座青金色符文石碑似乎在唤醒沉睡的古遗迹哨兵骷髅，千万别贸然靠近。",
				"从石碑上的风蚀铭文来看，古代先民曾将这座北郊祭坛与城内 +24m 晨风大圣堂的风铃共鸣相连……",
			],
		},
	]

	_interact_anchors = [
		{
			"id": "outskirts_vista_plaque", "kind": "summit_lore", "name": "悬崖望远镜观景台",
			"label": "[E] 望远镜观景台 · 眺望晨风王都全景",
			"pos": Vector3(58.0, VISTA_Y, -156.8), "radius": 2.9,
			"line": "举起黄铜单筒望远镜向南远眺：四拱跨海石桥稳稳架在翡翠海峡之上，敞开的北城门后方依次矗立着 +9m 商业环廊、+18m 风铃喷泉广场与 +24m 晨风大圣堂和巨风车！",
		},
		{
			"id": "outskirts_ruin_obelisk", "kind": "chapel_lore", "name": "古代风蚀符文石碑",
			"label": "[E] 调查古代风蚀符文石碑",
			"pos": Vector3(0.0, RUINS_Y, -251.5), "radius": 3.0,
			"line": "青金色晶体在风蚀石柱顶缓缓旋转，碑面铭刻着晨风历代守望者的古文契约：「当北门重开、海风再鸣，越过北方山口之人将踏上远方大陆的新征途。」",
		},
		{
			"id": "outskirts_north_pass_exit", "kind": "chapel_lore", "name": "晨风北方山口",
			"label": "[E] 晨风北方山口 · 前往远方大陆（预留切图出口）",
			"pos": Vector3(0.0, PASS_Y, -284.0), "radius": 3.2,
			"line": "这里是晨风北境山谷的尽头——前方山道通往「晨风北方山口 · 远方大陆」下一张大地图（当前版本预留切图出口，敬请期待后续冒险章节！）。",
		},
	]
