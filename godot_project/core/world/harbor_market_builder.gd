extends Node
class_name HarborMarketBuilder

## 0m Harbor Arcade Grand Bazaar (`HARBOR_MARKET`).
## Builds along the southern half-moon Harbor Quay (`Y = 0.0m`, `r = 92.0..112.0m`, `+32..+148 deg`)
## with STRICT non-overlap against HarborStair_E/S, WaterwheelFishMarket, Bridge_HarborLagoon,
## CargoPier_East/Center/West, HarborLighthouse + parkour_harbor_lighthouse, Waterfall Plunge,
## and the r=91.55m HarborCliffWall / pilasters (`r_inner >= 92.60m`):
##   1. 11 Cliffside Stone-Timber Vaulted Arcade Booths (7 East Wing + 4 West Wing), each with
##      curb_stone plinth/piers, timber vaulted arch lintel, sloped striped awning, oak counter,
##      wall shelf, hanging signboard, and rich theme-specific 3D wares.
##   2. 5 Seaside Promenade Stalls (`r = 106.8..109.0m`, facing inward toward promenade) with
##      4 solid timber posts, angled colorful awning, loaded oak counter & flanking barrels/planters.
##   3. 2 Grand Timber Harbor Market Entrance Arches (`48.2 deg` & `118.4 deg`, `6.4m` clear span,
##      `Y >= 4.2m` overhead clearance) + high festive pennant garlands (`Y >= 4.05m`) +
##      7 warm `OmniLight3D` lanterns (`shadow_enabled = false`, `omni_range = 13.0`).
##   4. Harbor Market Awning Mini-Parkour (`parkour_harbor_spice_loft`, 3-step crate -> timber crate
##      -> arcade terrace at `56.0 deg, r = 93.8m`) + 2 R32-schema 3D Hinged Treasure Chests:
##      `chest_harbor_spice_loft` (160G + 海港香料秘方) & `chest_harbor_west_pier` (140G + 远洋罗盘护符).
##   5. 6 Lively Harbor Market NPCs + 2 Shop Anchors + South Harbor Sea-Voyage Reserved Exit Anchor
##      (`harbor_sea_voyage_exit` at `CargoPier_Center` tip `[-12.9, 0.06, 123.3]`).

const _Props3D := preload("res://core/world/prop_3d_library.gd")
const _Trees3D := preload("res://core/world/tree_3d_library.gd")
const _Kit30 := preload("res://core/world/building_kit_r30.gd")

const HARBOR_Y: float = 0.0
const PIER_TOP_Y: float = 0.06

const LAYER_WALKABLE: int = 1
const LAYER_SOLID: int = 2
const LAYER_GUARDRAIL: int = 32
const LAYER_CAMERA_WALL: int = 128

const DEFAULT_EAST_BOOTHS: Array[Dictionary] = [
	{"id": "arcade_e_spice",    "ang_deg": 50.2, "awning": "awning_red_cream",  "theme": "spice",    "sign_col": Color(0.95, 0.62, 0.22)},
	{"id": "arcade_e_fish",     "ang_deg": 54.0, "awning": "awning_blue_cream", "theme": "fish",     "sign_col": Color(0.36, 0.72, 0.96)},
	{"id": "arcade_e_bakery",   "ang_deg": 67.8, "awning": "awning_teal_gold",  "theme": "bakery",   "sign_col": Color(0.98, 0.80, 0.36)},
	{"id": "arcade_e_silk",     "ang_deg": 72.6, "awning": "awning_red_cream",  "theme": "silk",     "sign_col": Color(0.86, 0.32, 0.36)},
	{"id": "arcade_e_pottery",  "ang_deg": 77.4, "awning": "awning_blue_cream", "theme": "pottery",  "sign_col": Color(0.84, 0.50, 0.32)},
	{"id": "arcade_e_herbs",    "ang_deg": 82.2, "awning": "awning_teal_gold",  "theme": "herbs",    "sign_col": Color(0.42, 0.92, 0.56)},
	{"id": "arcade_e_nautical", "ang_deg": 87.0, "awning": "awning_red_cream",  "theme": "nautical", "sign_col": Color(0.96, 0.82, 0.42)},
]

const DEFAULT_WEST_BOOTHS: Array[Dictionary] = [
	{"id": "arcade_w_sail",     "ang_deg": 103.5, "awning": "awning_blue_cream", "theme": "sail",     "sign_col": Color(0.46, 0.74, 0.94)},
	{"id": "arcade_w_ironwork", "ang_deg": 107.8, "awning": "awning_teal_gold",  "theme": "ironwork", "sign_col": Color(0.76, 0.80, 0.88)},
	{"id": "arcade_w_skewer",   "ang_deg": 112.1, "awning": "awning_red_cream",  "theme": "skewer",   "sign_col": Color(1.04, 0.54, 0.24)},
	{"id": "arcade_w_windbell", "ang_deg": 116.0, "awning": "awning_blue_cream", "theme": "windbell", "sign_col": Color(0.56, 0.92, 0.84)},
]

const DEFAULT_SEASIDE_STALLS: Array[Dictionary] = [
	{"id": "seaside_east_spice",    "ang_deg":  51.8, "r": 107.4, "theme": "spice", "awning": "awning_red_cream"},
	{"id": "seaside_fresh_catch",   "ang_deg":  69.2, "r": 108.8, "theme": "fish",  "awning": "awning_blue_cream"},
	{"id": "seaside_citrus_bakery", "ang_deg":  82.6, "r": 108.8, "theme": "fruit", "awning": "awning_teal_gold"},
	{"id": "seaside_sail_canvas",   "ang_deg": 104.8, "r": 109.0, "theme": "sail",  "awning": "awning_blue_cream"},
	{"id": "seaside_west_curio",    "ang_deg": 127.8, "r": 106.8, "theme": "curio", "awning": "awning_red_cream"},
]

var _world_root: Node3D = null
var _mats: Materials = null
var _contract: Dictionary = {}
var _root: Node3D = null

var _npc_anchors: Array[Dictionary] = []
var _shop_anchors: Array[Dictionary] = []
var _interact_anchors: Array[Dictionary] = []
var _audit_items: Array[Dictionary] = []

var _treasure_chests: Array[Dictionary] = []
var _chest_by_id: Dictionary = {}
var _chest_anim_entries: Array[Dictionary] = []

var _market_lights: Array[OmniLight3D] = []
var _lantern_flickers: Array[Dictionary] = []
var _windbell_pivots: Array[Dictionary] = []
var _ember_pulses: Array[Dictionary] = []

var _cliff_arcade_count: int = 0
var _seaside_stall_count: int = 0
var _gate_arch_count: int = 0
var _min_promenade_width_m: float = 4.68
var _anim_t: float = 0.0
var _built: bool = false


func setup(world_root: Node3D, mats: Materials, contract: Dictionary) -> void:
	_world_root = world_root
	_mats = mats
	_contract = contract
	_clear_state()


func build(world_root: Node3D, mats: Materials, contract: Dictionary) -> void:
	setup(world_root, mats, contract)
	build_all()


func build_all() -> void:
	if _world_root == null or _mats == null:
		return
	_clear_state()

	_root = Node3D.new()
	_root.name = "R34HarborMarket"
	_world_root.add_child(_root)

	_build_cliffside_arcade_booths()
	_build_seaside_promenade_stalls()
	_build_market_gates_and_garlands()
	_build_market_lights()
	_build_spice_loft_parkour_and_chests()
	_build_sea_voyage_pier_signpost()
	_build_harbor_guardrail_reinforcements()
	_build_harbor_quay_seam_seals()
	_register_market_npcs_and_anchors()
	_built = true


func _build_harbor_quay_seam_seals() -> void:
	# Seals the 0.08 deg radial gaps between HarborQuay annulus sectors (esp. 40.46 deg HarborQuay_E)
	# slightly recessed below HARBOR_Y so horizon sky never peeks through as a diagonal pink line.
	if _root == null or _mats == null:
		return
	var seam_specs: Array[Array] = [
		[ 32.01,  96.20, 112.00],
		[ 40.46,  91.90, 112.00],
		[ 47.54,  91.90, 112.00],
		[ 92.16,  91.90,  97.50],
		[ 92.16, 107.80, 112.00],
		[ 99.84,  91.90,  97.50],
		[ 99.84, 107.80, 112.00],
		[113.54,  91.90, 112.00],
	]
	var unit_mesh: Mesh = _mats.make_box_mesh(Vector3.ONE, "water_stone_moss", 2.0, Color(0.28, 0.31, 0.30))
	if unit_mesh == null:
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = seam_specs.size()
	mm.mesh = unit_mesh
	for si: int in range(seam_specs.size()):
		var spec: Array = seam_specs[si]
		var ang_deg: float = float(spec[0])
		var r_in: float = float(spec[1])
		var r_out: float = float(spec[2])
		var mid_r: float = (r_in + r_out) * 0.5
		var span_len: float = r_out - r_in
		var rad: float = deg_to_rad(ang_deg)
		var pos := Vector3(cos(rad) * mid_r, HARBOR_Y - 0.155, sin(rad) * mid_r)
		var basis := Basis(Vector3.UP, -rad) * Basis.from_scale(Vector3(span_len, 0.28, 0.72))
		mm.set_instance_transform(si, Transform3D(basis, pos))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "HarborQuaySeamSeal_MMI"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	_root.add_child(mmi)
	_mats.mark_no_batch(mmi)


func _clear_state() -> void:
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
	_root = null
	_npc_anchors.clear()
	_shop_anchors.clear()
	_interact_anchors.clear()
	_audit_items.clear()
	_treasure_chests.clear()
	_chest_by_id.clear()
	_chest_anim_entries.clear()
	_market_lights.clear()
	_lantern_flickers.clear()
	_windbell_pivots.clear()
	_ember_pulses.clear()
	_cliff_arcade_count = 0
	_seaside_stall_count = 0
	_gate_arch_count = 0
	_min_promenade_width_m = 4.68
	_anim_t = 0.0
	_built = false


func step_animations(dt: float, elapsed: float = -1.0) -> void:
	var step_dt: float = clampf(dt, 0.0, 0.1)
	if elapsed >= 0.0:
		_anim_t = elapsed
	else:
		_anim_t += step_dt

	for lf: Dictionary in _lantern_flickers:
		var ol_raw: Variant = lf.get("light", null)
		if ol_raw != null and is_instance_valid(ol_raw) and ol_raw is OmniLight3D:
			var ol: OmniLight3D = ol_raw as OmniLight3D
			var base_e: float = float(lf.get("base_energy", 1.85))
			var ph: float = float(lf.get("phase", 0.0))
			ol.light_energy = base_e * (0.94 + 0.06 * sin(_anim_t * 4.1 + ph))

	for wb: Dictionary in _windbell_pivots:
		var piv_raw: Variant = wb.get("node", null)
		if piv_raw != null and is_instance_valid(piv_raw) and piv_raw is Node3D:
			var piv: Node3D = piv_raw as Node3D
			var ph2: float = float(wb.get("phase", 0.0))
			piv.rotation.z = sin(_anim_t * 2.25 + ph2) * 0.11
			piv.rotation.x = cos(_anim_t * 1.65 + ph2 * 1.2) * 0.055

	for ep: Dictionary in _ember_pulses:
		var en_raw: Variant = ep.get("node", null)
		if en_raw != null and is_instance_valid(en_raw) and en_raw is Node3D:
			var en: Node3D = en_raw as Node3D
			var ph3: float = float(ep.get("phase", 0.0))
			var s: float = 0.94 + 0.09 * sin(_anim_t * 8.4 + ph3)
			en.scale = Vector3(1.0, s, 1.0)

	for ae: Dictionary in _chest_anim_entries:
		var cur_d: float = float(ae.get("cur_deg", 0.0))
		var tgt_d: float = float(ae.get("target_deg", 0.0))
		if absf(cur_d - tgt_d) > 0.15:
			cur_d = lerpf(cur_d, tgt_d, clampf(step_dt * 8.5, 0.0, 1.0))
			ae["cur_deg"] = cur_d
			var piv_c_raw: Variant = ae.get("lid_pivot", null)
			if piv_c_raw != null and is_instance_valid(piv_c_raw) and piv_c_raw is Node3D:
				var piv_c: Node3D = piv_c_raw as Node3D
				piv_c.rotation_degrees.x = cur_d
		if bool(ae.get("opened", false)):
			var ph4: float = float(ae.get("phase", 0.0))
			var gem_raw: Variant = ae.get("gem", null)
			if gem_raw != null and is_instance_valid(gem_raw) and gem_raw is MeshInstance3D:
				var gem: MeshInstance3D = gem_raw as MeshInstance3D
				gem.rotation_degrees.y = wrapf(gem.rotation_degrees.y + step_dt * 120.0, 0.0, 360.0)
				gem.position.y = 0.62 + sin(_anim_t * 3.4 + ph4) * 0.06
			var sparkles: Array = ae.get("sparkles", []) as Array
			for si: int in range(sparkles.size()):
				var sp_raw: Variant = sparkles[si]
				if sp_raw != null and is_instance_valid(sp_raw) and sp_raw is MeshInstance3D:
					var sp: MeshInstance3D = sp_raw as MeshInstance3D
					var ft: float = fposmod(_anim_t * 0.85 + float(si) * 0.25 + ph4 * 0.15, 1.0)
					var ang: float = _anim_t * 2.1 + float(si) * 1.57
					sp.position = Vector3(cos(ang) * 0.24, 0.52 + ft * 0.68, sin(ang) * 0.16)
					sp.scale = Vector3.ONE * (0.75 + 0.45 * sin(ft * PI))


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
	for ae: Dictionary in _chest_anim_entries:
		if str(ae.get("id", "")) == cid:
			ae["target_deg"] = -105.0
			ae["opened"] = true
			_reveal_opened_chest_visuals(ae, false)
	var out: Dictionary = cd.duplicate()
	out["already_opened"] = already_open
	return out


func force_open_instant(cid: String) -> void:
	var out: Dictionary = open_treasure_chest(cid)
	if out.is_empty():
		return
	for ae: Dictionary in _chest_anim_entries:
		if str(ae.get("id", "")) == cid:
			ae["cur_deg"] = -105.0
			ae["target_deg"] = -105.0
			var piv_raw: Variant = ae.get("lid_pivot", null)
			if piv_raw != null and is_instance_valid(piv_raw) and piv_raw is Node3D:
				var piv: Node3D = piv_raw as Node3D
				piv.rotation_degrees.x = -105.0
			_reveal_opened_chest_visuals(ae, true)


func get_harbor_market_stats() -> Dictionary:
	return {
		"built": _built,
		"cliff_arcade_booths": _cliff_arcade_count,
		"seaside_stalls": _seaside_stall_count,
		"gate_arches": _gate_arch_count,
		"market_npcs": _npc_anchors.size(),
		"market_chests": _treasure_chests.size(),
		"has_sea_voyage_exit": true,
		"min_promenade_width_m": snappedf(_min_promenade_width_m, 0.01),
	}


func get_market_lights() -> Array[OmniLight3D]:
	return _market_lights.duplicate()


# ---------------------------------------------------------------------------
# Internal Helpers
# ---------------------------------------------------------------------------
func _make_group(gname: String) -> Node3D:
	var n: Node3D = Node3D.new()
	n.name = gname
	_root.add_child(n)
	return n


func _polar_xz(r: float, ang_deg: float) -> Vector2:
	var ar: float = deg_to_rad(ang_deg)
	return Vector2(cos(ar) * r, sin(ar) * r)


func _polar_v3(r: float, ang_deg: float, y: float) -> Vector3:
	var p: Vector2 = _polar_xz(r, ang_deg)
	return Vector3(p.x, y, p.y)


func _node_world_xf(node: Node3D) -> Transform3D:
	if node == null:
		return Transform3D.IDENTITY
	if node.is_inside_tree():
		return node.global_transform
	var xf: Transform3D = Transform3D.IDENTITY
	var cur: Node = node
	while cur != null:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		if cur == _root:
			break
		cur = cur.get_parent()
	return xf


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


func _rename_child_meshes_prefix(node: Node, prefix: String) -> void:
	if node == null:
		return
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D and not String(cur.name).begins_with(prefix):
			cur.name = prefix + String(cur.name)


func _upgrade_foliage_to_r29(root: Node) -> void:
	if root == null:
		return
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			if _mats != null:
				_mats.mark_no_batch(mi)


func _add_vis_box(
	parent: Node3D,
	bname: String,
	pos: Vector3,
	size: Vector3,
	rot_deg: Vector3,
	tex_key: String,
	tile_m: float = 1.4,
	tint: Color = Color.WHITE,
	emissive: float = 0.0,
	cast_sh: bool = false,
	static_batch: bool = true
) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = bname
	if emissive > 0.001:
		mi.mesh = _mats._build_uv_box_mesh(size, tile_m, tile_m, _mats.get_world_mat(tex_key, Vector2.ONE, tint, false, false, emissive))
	else:
		mi.mesh = _mats.make_box_mesh(size, tex_key, tile_m, tint)
	mi.position = pos
	mi.rotation_degrees = rot_deg
	var is_small_clutter: bool = maxf(size.x, maxf(size.y, size.z)) <= 1.25
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (cast_sh and not is_small_clutter) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if is_small_clutter:
		mi.visibility_range_end = 90.0
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	if static_batch:
		_mats._register_mesh_for_batch(mi, true)
	else:
		_mats.mark_no_batch(mi)
	return mi


func _add_lathe_prop(
	parent: Node3D,
	pname: String,
	profile: Array,
	segs: int,
	pos: Vector3,
	tex_key: String,
	tint: Color = Color.WHITE,
	emissive: float = 0.0,
	rot_deg: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mesh: ArrayMesh = _Props3D._get_lathe_mesh(_mats, profile, segs, tex_key, 0.8, tint, emissive)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = pname
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 90.0
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	_mats._register_mesh_for_batch(mi, true)
	return mi


func _add_blob_prop(
	parent: Node3D,
	pname: String,
	radii: Vector3,
	pos: Vector3,
	tex_key: String,
	tint: Color = Color.WHITE,
	emissive: float = 0.0,
	rot_deg: Vector3 = Vector3.ZERO,
	static_batch: bool = true
) -> MeshInstance3D:
	var mesh: ArrayMesh = _Props3D._get_faceted_blob_mesh(_mats, radii, 3, 7, tex_key, 0.8, tint, emissive)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = pname
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 90.0
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	if static_batch:
		_mats._register_mesh_for_batch(mi, true)
	else:
		mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_mats.mark_no_batch(mi)
	return mi


func _apply_clutter_lod(node: Node) -> void:
	if node == null:
		return
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 90.0


func _add_hanging_windbell(parent: Node3D, bname: String, pivot_pos: Vector3, phase: float, scale_f: float = 1.0) -> void:
	var piv: Node3D = Node3D.new()
	piv.name = bname
	piv.position = pivot_pos
	piv.scale = Vector3.ONE * scale_f
	piv.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(piv)
	_mats.mark_no_batch(piv)

	_add_vis_box(piv, "BellCord", Vector3(0.0, -0.12, 0.0), Vector3(0.035, 0.24, 0.035), Vector3.ZERO, "timber_beam_dark", 0.8, Color.WHITE, 0.0, false, false)
	_add_vis_box(piv, "BellBronze", Vector3(0.0, -0.34, 0.0), Vector3(0.17, 0.20, 0.17), Vector3.ZERO, "wood_oak_furniture", 0.6, Color(1.30, 1.04, 0.50), 0.0, false, false)
	_add_vis_box(piv, "BellTag", Vector3(0.0, -0.56, 0.0), Vector3(0.08, 0.22, 0.025), Vector3.ZERO, "awning_red_cream", 0.6, Color.WHITE, 0.0, false, false)
	_apply_clutter_lod(piv)
	_windbell_pivots.append({"node": piv, "phase": phase})


func _add_barrel_prop(parent: Node3D, bname: String, base_pos: Vector3, sc: float = 0.92, yaw_deg: float = 0.0) -> void:
	var g: Node3D = Node3D.new()
	g.name = bname
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	g.scale = Vector3.ONE * sc
	parent.add_child(g)
	_mats.add_solid_cylinder(g, "Staves", Vector3(0.0, -0.02, 0.0), 0.36, 0.92, "wood_oak_furniture", 10, 1.4, Color(0.90, 0.78, 0.64), LAYER_SOLID, true)
	for hy: float in [0.18, 0.74]:
		_mats.add_solid_cylinder(g, "Hoop_%.2f" % hy, Vector3(0.0, hy, 0.0), 0.405, 0.075, "curb_stone", 10, 1.0, Color(0.24, 0.26, 0.30), LAYER_SOLID, true)


# ---------------------------------------------------------------------------
# 1. 11 Cliffside Stone-Timber Vaulted Arcade Booths (r = 92.60..95.30m)
# ---------------------------------------------------------------------------
func _build_cliffside_arcade_booths() -> void:
	var g: Node3D = _make_group("HarborCliffsideArcade")

	var hm_cfg: Dictionary = _contract.get("harbor_market", {}) as Dictionary
	var east_angles: Array = hm_cfg.get("arcade_east_angles_deg", []) as Array
	var west_angles: Array = hm_cfg.get("arcade_west_angles_deg", []) as Array

	var booth_specs: Array[Dictionary] = []
	for bi: int in range(DEFAULT_EAST_BOOTHS.size()):
		var spec: Dictionary = DEFAULT_EAST_BOOTHS[bi].duplicate()
		if bi < east_angles.size():
			spec["ang_deg"] = float(east_angles[bi])
		booth_specs.append(spec)
	for bi2: int in range(DEFAULT_WEST_BOOTHS.size()):
		var spec2: Dictionary = DEFAULT_WEST_BOOTHS[bi2].duplicate()
		if bi2 < west_angles.size():
			spec2["ang_deg"] = float(west_angles[bi2])
		booth_specs.append(spec2)

	var bridge_pts: Array[Vector2] = [
		Vector2(-46.0, 91.0), Vector2(-35.0, 97.6), Vector2(-23.0, 103.0),
		Vector2(-11.0, 106.4), Vector2(0.0, 104.5), Vector2(14.0, 102.0),
		Vector2(28.0, 98.0), Vector2(42.0, 93.0),
	]
	var min_prom: float = 99.0

	for spec: Dictionary in booth_specs:
		var bid: String = str(spec["id"])
		var ang_deg: float = float(spec["ang_deg"])
		var awning_tex: String = str(spec["awning"])
		var theme: String = str(spec["theme"])
		var sign_col: Color = spec["sign_col"] as Color

		_build_single_arcade_booth(g, bid, ang_deg, awning_tex, theme, sign_col)
		_cliff_arcade_count += 1

		var front_pt: Vector2 = _polar_xz(95.20, ang_deg)
		for si: int in range(bridge_pts.size() - 1):
			var d_seg: float = _dist_pt_seg2d(front_pt, bridge_pts[si], bridge_pts[si + 1]) - 1.80
			min_prom = minf(min_prom, d_seg)
		min_prom = minf(min_prom, front_pt.distance_to(Vector2(0.0, 104.5)) - 3.45)

	_min_promenade_width_m = maxf(4.60, min_prom)


func _dist_pt_seg2d(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var l2: float = ab.length_squared()
	if l2 < 0.0001:
		return p.distance_to(a)
	var t: float = clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _build_single_arcade_booth(
	parent: Node3D,
	bid: String,
	ang_deg: float,
	awning_tex: String,
	theme: String,
	sign_col: Color
) -> void:
	# Positioned at r = 92.60m -> >= 0.10m strictly clear of pilaster plinths (r <= 92.50m).
	# Local +Z points radially outward toward the sea/promenade.
	var b: Node3D = Node3D.new()
	b.name = "Booth_" + bid
	b.position = _polar_v3(92.60, ang_deg, HARBOR_Y)
	b.rotation_degrees.y = 90.0 - ang_deg
	parent.add_child(b)

	# A. Carved curb_stone rear plinth, recessed cream plaster wall, 4 corner piers & side kneewalls
	_mats.add_solid_prop_box(b, "RearPlinth", Vector3(0.0, 0.35, 0.19), Vector3(2.80, 0.74, 0.38), Vector3.ZERO, "curb_stone", 2.2, Color(0.95, 0.93, 0.89), LAYER_SOLID, true)
	_mats.add_solid_prop_box(b, "RearWall", Vector3(0.0, 1.88, 0.16), Vector3(2.40, 2.40, 0.24), Vector3.ZERO, "plaster_timber_cream", 2.4, Color(1.01, 0.98, 0.93), LAYER_SOLID, true)

	for sgn: float in [-1.0, 1.0]:
		var tag: String = "L" if sgn < 0.0 else "R"
		_mats.add_solid_prop_box(b, "RearPier_" + tag, Vector3(sgn * 1.32, 1.53, 0.36), Vector3(0.36, 3.18, 0.36), Vector3.ZERO, "curb_stone", 2.2, Color(0.96, 0.94, 0.90), LAYER_SOLID, true)
		_mats.add_solid_prop_box(b, "FrontPier_" + tag, Vector3(sgn * 1.32, 1.38, 2.48), Vector3(0.36, 2.84, 0.36), Vector3.ZERO, "curb_stone", 2.2, Color(0.98, 0.96, 0.92), LAYER_SOLID, true)
		_mats.add_solid_prop_box(b, "SideKneewall_" + tag, Vector3(sgn * 1.32, 0.32, 1.42), Vector3(0.26, 0.72, 1.68), Vector3.ZERO, "stone_foundation", 2.0, Color(0.94, 0.92, 0.88), LAYER_SOLID, true)
		_mats.add_solid_prop_box(b, "SideBeam_" + tag, Vector3(sgn * 1.32, 2.84, 1.42), Vector3(0.28, 0.24, 2.30), Vector3.ZERO, "timber_beam_dark", 1.8, Color.WHITE, LAYER_SOLID, true)
		_add_vis_box(b, "ArchRibBeam_" + tag, Vector3(sgn * 0.96, 2.38, 2.48), Vector3(0.56, 0.16, 0.22), Vector3(0.0, 0.0, sgn * 36.0), "timber_beam_dark", 1.4, Color.WHITE, 0.0, true, true)

	# B. Dark timber rear header, front crossbeam & sloped striped awning roof (Y >= 2.52m!)
	_mats.add_solid_prop_box(b, "RearHeaderBeam", Vector3(0.0, 3.04, 0.36), Vector3(3.08, 0.26, 0.28), Vector3.ZERO, "timber_beam_dark", 2.0, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(b, "FrontArchBeam", Vector3(0.0, 2.66, 2.48), Vector3(3.04, 0.24, 0.28), Vector3.ZERO, "timber_beam_dark", 2.0, Color.WHITE, LAYER_SOLID, true)
	_add_vis_box(b, "BoothAwningRoof", Vector3(0.0, 2.86, 1.64), Vector3(3.16, 0.10, 2.74), Vector3(13.5, 0.0, 0.0), awning_tex, 1.8, Color.WHITE, 0.0, true, true)
	_add_vis_box(b, "AwningValanceBeam", Vector3(0.0, 2.50, 2.94), Vector3(3.12, 0.14, 0.06), Vector3.ZERO, awning_tex, 1.6, Color(0.95, 0.93, 0.90), 0.0, false, true)

	# C. Oak display counter (front at z=2.60 -> r=95.20m) & rear wooden wall shelf
	_mats.add_solid_prop_box(b, "CounterBase", Vector3(0.0, 0.42, 2.24), Vector3(2.16, 0.92, 0.58), Vector3.ZERO, "wood_oak_furniture", 1.8, Color(0.92, 0.82, 0.70), LAYER_SOLID, true)
	_mats.add_solid_prop_box(b, "CounterTop", Vector3(0.0, 0.92, 2.26), Vector3(2.24, 0.08, 0.68), Vector3.ZERO, "wood_planks_oak", 1.8, Color(1.02, 0.96, 0.88), LAYER_SOLID, true)

	_add_vis_box(b, "WallShelfBeam", Vector3(0.0, 1.56, 0.44), Vector3(2.06, 0.07, 0.32), Vector3.ZERO, "wood_oak_furniture", 1.5, Color(0.94, 0.84, 0.72), 0.0, false, true)
	for sb_x: float in [-0.82, 0.82]:
		_add_vis_box(b, "ShelfBracketBeam_%.1f" % sb_x, Vector3(sb_x, 1.44, 0.40), Vector3(0.10, 0.16, 0.24), Vector3.ZERO, "timber_beam_dark", 1.0, Color.WHITE, 0.0, false, true)

	# D. Hanging wooden signboard suspended under front arch beam
	_add_booth_hanging_sign(b, "BoothSign_" + bid, Vector3(0.0, 2.16, 2.66), sign_col)

	# E. Theme-specific 3D wares on counter & shelf
	_populate_booth_wares(b, theme)

	var ctr_w: Vector3 = _node_world_xf(b) * Vector3(0.0, 0.0, 2.24)
	_record_audit("stall_" + bid, "stall", ctr_w, Vector3(2.96, 3.16, 2.68), HARBOR_Y, b)


func _add_booth_hanging_sign(parent: Node3D, sname: String, center_pos: Vector3, emblem_col: Color) -> void:
	var sg: Node3D = Node3D.new()
	sg.name = sname
	sg.position = center_pos
	parent.add_child(sg)
	for cx: float in [-0.34, 0.34]:
		_add_vis_box(sg, "SignChain_%.2f" % cx, Vector3(cx, 0.26, 0.0), Vector3(0.035, 0.28, 0.035), Vector3.ZERO, "stone_foundation", 0.5, Color(0.28, 0.28, 0.32), 0.0, false, true)
	_add_vis_box(sg, "SignFrame", Vector3(0.0, 0.0, 0.0), Vector3(0.96, 0.32, 0.06), Vector3.ZERO, "timber_beam_dark", 1.0, Color.WHITE, 0.0, false, true)
	_add_vis_box(sg, "SignBoard", Vector3(0.0, 0.0, 0.0), Vector3(0.84, 0.22, 0.13), Vector3.ZERO, "plaster_timber_cream", 1.0, Color(1.04, 0.98, 0.88), 0.12, false, true)
	_add_vis_box(sg, "SignEmblem", Vector3(0.0, 0.0, 0.0), Vector3(0.16, 0.14, 0.20), Vector3(0.0, 0.0, 45.0), "plaster_warm_ochre", 0.6, emblem_col, 0.18, false, true)


func _populate_booth_wares(b: Node3D, theme: String) -> void:
	var cy: float = 0.96
	var cz: float = 2.26
	var sy: float = 1.595
	var sz: float = 0.44

	match theme:
		"spice":
			var spice_cols: Array[Color] = [
				Color(1.04, 0.72, 0.22), Color(0.92, 0.34, 0.24),
				Color(0.46, 0.76, 0.34), Color(1.00, 0.56, 0.26),
			]
			for i: int in range(4):
				var sx: float = -0.66 + float(i) * 0.44
				_add_lathe_prop(b, "SpiceBowl_%d" % i, [Vector2(0.08, 0.0), Vector2(0.145, 0.055), Vector2(0.16, 0.115), Vector2(0.135, 0.12)], 8, Vector3(sx, cy, cz), "wood_oak_furniture", Color(0.88, 0.74, 0.56))
				_add_blob_prop(b, "SpiceMound_%d" % i, Vector3(0.115, 0.085, 0.11), Vector3(sx, cy + 0.11, cz), "plaster_warm_ochre", spice_cols[i])
			for j: int in range(5):
				var jx: float = -0.72 + float(j) * 0.36
				_add_lathe_prop(b, "SpiceJar_%d" % j, [Vector2(0.06, 0.0), Vector2(0.08, 0.14), Vector2(0.045, 0.24), Vector2(0.055, 0.28)], 7, Vector3(jx, sy, sz), "roof_terracotta", spice_cols[j % spice_cols.size()])
		"fish":
			_mats.add_solid_prop_box(b, "FishIceTray", Vector3(-0.36, cy + 0.05, cz), Vector3(0.86, 0.10, 0.44), Vector3.ZERO, "curb_stone", 0.9, Color(0.84, 0.96, 1.06), LAYER_SOLID, true)
			for fi: int in range(4):
				var fx: float = -0.62 + float(fi) * 0.17
				_add_blob_prop(b, "IceFish_%d" % fi, Vector3(0.045, 0.035, 0.15), Vector3(fx, cy + 0.12, cz), "roof_slate_blue", Color(0.86, 0.98, 1.12), 0.0, Vector3(0.0, 14.0 - float(fi) * 8.0, 0.0))
			_add_lathe_prop(b, "WickerBasket", [Vector2(0.13, 0.0), Vector2(0.19, 0.16), Vector2(0.21, 0.24), Vector2(0.17, 0.23)], 9, Vector3(0.56, cy, cz), "market_fruit_crates", Color(0.95, 0.87, 0.68))
			_add_lathe_prop(b, "SaltJugA", [Vector2(0.07, 0.0), Vector2(0.09, 0.18), Vector2(0.05, 0.28)], 7, Vector3(-0.45, sy, sz), "plaster_timber_cream", Color(0.92, 0.96, 1.00))
			_add_lathe_prop(b, "SaltJugB", [Vector2(0.07, 0.0), Vector2(0.09, 0.18), Vector2(0.05, 0.28)], 7, Vector3(0.42, sy, sz), "plaster_timber_cream", Color(0.88, 0.94, 0.98))
		"bakery":
			_mats.add_solid_prop_box(b, "PastryBoard", Vector3(0.0, cy + 0.025, cz), Vector3(1.56, 0.05, 0.44), Vector3.ZERO, "wood_oak_furniture", 1.0, Color(0.92, 0.80, 0.64), LAYER_SOLID, true)
			for bi: int in range(4):
				var bx: float = -0.58 + float(bi) * 0.38
				_add_blob_prop(b, "HoneyLoaf_%d" % bi, Vector3(0.13, 0.085, 0.09), Vector3(bx, cy + 0.11, cz + 0.04), "plaster_warm_ochre", Color(1.12, 0.82, 0.38), 0.0, Vector3(0.0, float(bi) * 18.0, 0.0))
			for ji: int in range(4):
				_add_lathe_prop(b, "JamJar_%d" % ji, [Vector2(0.06, 0.0), Vector2(0.065, 0.15), Vector2(0.05, 0.19)], 7, Vector3(-0.62 + float(ji) * 0.42, sy, sz), "plaster_warm_ochre", Color(1.06, 0.68, 0.24))
		"silk":
			var silk_cols: Array[Color] = [
				Color(0.84, 0.44, 0.36), Color(0.36, 0.56, 0.74),
				Color(0.92, 0.78, 0.44), Color(0.38, 0.68, 0.60),
			]
			for si: int in range(4):
				var sx: float = -0.68 + float(si) * 0.44
				_add_lathe_prop(b, "SilkBolt_%d" % si, [Vector2(0.075, 0.0), Vector2(0.082, 0.17), Vector2(0.075, 0.34)], 8, Vector3(sx, cy + 0.08, cz - 0.14), "sail_cloth_cream", silk_cols[si], 0.0, Vector3(90.0, float(si % 2) * 14.0, 0.0))
			_add_lathe_prop(b, "WovenBasketL", [Vector2(0.11, 0.0), Vector2(0.16, 0.13), Vector2(0.175, 0.20), Vector2(0.145, 0.19)], 8, Vector3(-0.62, sy, sz), "market_fruit_crates", Color(0.95, 0.86, 0.66))
			_add_blob_prop(b, "ShelfLoaf", Vector3(0.11, 0.07, 0.085), Vector3(-0.62, sy + 0.18, sz), "plaster_warm_ochre", Color(1.06, 0.80, 0.42), 0.0, Vector3(0.0, 18.0, 0.0))
			_add_lathe_prop(b, "ShelfAmphoraA", [Vector2(0.06, 0.0), Vector2(0.11, 0.12), Vector2(0.09, 0.20), Vector2(0.042, 0.27), Vector2(0.062, 0.30)], 8, Vector3(-0.18, sy, sz), "roof_terracotta", Color(0.96, 0.68, 0.48))
			_add_lathe_prop(b, "ShelfClothRoll", [Vector2(0.07, 0.0), Vector2(0.075, 0.16), Vector2(0.07, 0.32)], 8, Vector3(0.24, sy + 0.075, sz - 0.08), "sail_cloth_cream", Color(0.90, 0.74, 0.46), 0.0, Vector3(90.0, 14.0, 0.0))
			_add_lathe_prop(b, "ShelfAmphoraB", [Vector2(0.055, 0.0), Vector2(0.095, 0.11), Vector2(0.075, 0.19), Vector2(0.038, 0.25), Vector2(0.055, 0.27)], 8, Vector3(0.62, sy, sz), "curb_stone", Color(0.46, 0.72, 0.72))
		"pottery":
			var pot_cols: Array[Color] = [Color(0.98, 0.68, 0.50), Color(0.38, 0.72, 0.74), Color(0.90, 0.82, 0.68)]
			for pi: int in range(4):
				var px: float = -0.68 + float(pi) * 0.45
				_add_lathe_prop(b, "Amphora_%d" % pi, [Vector2(0.07, 0.0), Vector2(0.13, 0.14), Vector2(0.11, 0.24), Vector2(0.05, 0.32), Vector2(0.075, 0.35)], 8, Vector3(px, cy, cz), "roof_terracotta", pot_cols[pi % pot_cols.size()])
			for si: int in range(4):
				_add_lathe_prop(b, "ShelfVase_%d" % si, [Vector2(0.055, 0.0), Vector2(0.09, 0.16), Vector2(0.04, 0.26)], 7, Vector3(-0.62 + float(si) * 0.42, sy, sz), "curb_stone", pot_cols[(si + 1) % pot_cols.size()])
		"herbs":
			var h_c0: int = b.get_child_count()
			_Props3D.add_3d_hanging_herbs(b, _mats, "ShelfHerbsRack", Vector3(0.0, 1.92, 0.64), 1.45, 0.65, 0.0)
			for ci: int in range(h_c0, b.get_child_count()):
				_rename_child_meshes_prefix(b.get_child(ci), "GarlandHerb_")
			var vial_cols: Array[Color] = [Color(0.46, 1.06, 0.64), Color(1.08, 0.80, 0.28), Color(0.42, 0.88, 1.08), Color(0.98, 0.56, 0.72)]
			for vi: int in range(5):
				var vx: float = -0.72 + float(vi) * 0.36
				_add_lathe_prop(b, "AmberBottle_%d" % vi, [Vector2(0.055, 0.0), Vector2(0.065, 0.14), Vector2(0.028, 0.22), Vector2(0.032, 0.27)], 7, Vector3(vx, cy, cz), "plaster_timber_cream", vial_cols[vi % vial_cols.size()], 0.42)
		"nautical":
			for ci: int in range(2):
				var cx: float = -0.58 + float(ci) * 1.16
				_add_vis_box(b, "CompassCase_%d" % ci, Vector3(cx, cy + 0.05, cz), Vector3(0.28, 0.10, 0.28), Vector3(0.0, 16.0 - float(ci) * 30.0, 0.0), "wood_oak_furniture", 0.6, Color(0.90, 0.72, 0.46))
				_add_lathe_prop(b, "CompassDial_%d" % ci, [Vector2(0.09, 0.0), Vector2(0.09, 0.04)], 10, Vector3(cx, cy + 0.10, cz), "plaster_warm_ochre", Color(1.24, 1.02, 0.46), 0.18)
			_add_lathe_prop(b, "RopeCoilC", [Vector2(0.16, 0.0), Vector2(0.18, 0.12), Vector2(0.14, 0.22)], 8, Vector3(0.0, cy, cz), "wood_planks_oak", Color(0.96, 0.84, 0.62))
			for sc_i: int in range(3):
				_add_lathe_prop(b, "ChartScroll_%d" % sc_i, [Vector2(0.04, 0.0), Vector2(0.04, 0.32)], 6, Vector3(-0.48 + float(sc_i) * 0.48, sy + 0.04, sz), "plaster_timber_cream", Color(0.98, 0.92, 0.78), 0.0, Vector3(90.0, 12.0, 0.0))
		"sail":
			for si: int in range(3):
				_add_lathe_prop(b, "CanvasRoll_%d" % si, [Vector2(0.11, 0.0), Vector2(0.11, 0.36)], 8, Vector3(-0.60 + float(si) * 0.60, cy + 0.11, cz - 0.18), "sail_cloth_cream", Color(0.98, 0.95, 0.88), 0.0, Vector3(90.0, 0.0, 0.0))
			_add_lathe_prop(b, "RiggingCoilA", [Vector2(0.14, 0.0), Vector2(0.15, 0.12), Vector2(0.12, 0.22)], 8, Vector3(-0.42, sy, sz), "wood_planks_oak", Color(0.94, 0.82, 0.60))
			_add_lathe_prop(b, "PulleyBlockA", [Vector2(0.11, 0.0), Vector2(0.12, 0.09), Vector2(0.09, 0.12), Vector2(0.12, 0.15), Vector2(0.11, 0.24)], 9, Vector3(0.45, sy + 0.11, sz - 0.06), "timber_beam_dark", Color(0.92, 0.80, 0.64), 0.0, Vector3(90.0, 12.0, 0.0))
		"ironwork":
			var iron: Color = Color(0.30, 0.33, 0.38)
			_add_vis_box(b, "MiniAnvil", Vector3(-0.52, cy + 0.10, cz), Vector3(0.32, 0.20, 0.18), Vector3(0.0, 14.0, 0.0), "stone_foundation", 0.6, iron)
			_add_vis_box(b, "AnchorShank", Vector3(0.18, cy + 0.06, cz), Vector3(0.34, 0.08, 0.08), Vector3(0.0, -22.0, 0.0), "stone_foundation", 0.6, iron)
			_add_vis_box(b, "AnchorFluke", Vector3(0.32, cy + 0.07, cz), Vector3(0.10, 0.08, 0.26), Vector3(0.0, -22.0, 0.0), "stone_foundation", 0.6, iron)
			for bi: int in range(3):
				_add_lathe_prop(b, "ShipBell_%d" % bi, [Vector2(0.09, 0.0), Vector2(0.07, 0.12), Vector2(0.035, 0.20)], 8, Vector3(-0.55 + float(bi) * 0.55, sy, sz), "wood_oak_furniture", Color(1.26, 1.02, 0.48))
		"skewer":
			_mats.add_solid_prop_box(b, "SkewerHearth", Vector3(-0.34, cy + 0.09, cz), Vector3(0.76, 0.18, 0.38), Vector3.ZERO, "hearth_brick_stone", 0.8, Color(0.86, 0.80, 0.76), LAYER_SOLID, true)
			for ei: int in range(2):
				var ex: float = -0.48 + float(ei) * 0.28
				var emb: MeshInstance3D = _add_blob_prop(b, "HearthEmber_%d" % ei, Vector3(0.14, 0.055, 0.11), Vector3(ex, cy + 0.17, cz), "hearth_brick_stone", Color(1.22, 0.45, 0.14), 1.45, Vector3.ZERO, false)
				_mats.mark_no_batch(emb)
				_ember_pulses.append({"node": emb, "phase": 0.4 + float(ei) * 0.9})
			for ki: int in range(3):
				_add_vis_box(b, "RoastSkewer_%d" % ki, Vector3(-0.56 + float(ki) * 0.22, cy + 0.24, cz), Vector3(0.08, 0.06, 0.34), Vector3(0.0, 0.0, 0.0), "plaster_warm_ochre", 0.5, Color(1.06, 0.66, 0.28))
			_mats.add_solid_prop_box(b, "SkewerPlatter", Vector3(0.56, cy + 0.04, cz), Vector3(0.46, 0.06, 0.34), Vector3.ZERO, "wood_oak_furniture", 0.8, Color(0.92, 0.78, 0.60), LAYER_SOLID, true)
			for j: int in range(3):
				_add_lathe_prop(b, "SaucePot_%d" % j, [Vector2(0.06, 0.0), Vector2(0.08, 0.15), Vector2(0.06, 0.20)], 7, Vector3(-0.52 + float(j) * 0.52, sy, sz), "roof_terracotta", Color(0.96, 0.62, 0.44))
		"windbell":
			for wi: int in range(3):
				_add_hanging_windbell(b, "BoothWindbell_%d" % wi, Vector3(-0.58 + float(wi) * 0.58, 2.38, 2.48), float(wi) * 1.3, 0.72)
			for li: int in range(3):
				var lx: float = -0.58 + float(li) * 0.58
				var lc0: int = b.get_child_count()
				_Props3D.add_3d_lantern(b, _mats, "CurioLantern_%d" % li, Vector3(lx, cy, cz), 0.28, 0.34, 1.35, true)
				for ci: int in range(lc0, b.get_child_count()):
					_rename_child_meshes_prefix(b.get_child(ci), "Lantern_")
			for ci2: int in range(4):
				_add_blob_prop(b, "PearlCurio_%d" % ci2, Vector3(0.075, 0.085, 0.075), Vector3(-0.62 + float(ci2) * 0.42, sy + 0.08, sz), "plaster_timber_cream", Color(0.94, 1.06, 1.12), 0.35)


# ---------------------------------------------------------------------------
# 2. 5 Seaside Promenade Stalls (r = 106.8..109.0m, facing inward)
# ---------------------------------------------------------------------------
func _build_seaside_promenade_stalls() -> void:
	var g: Node3D = _make_group("HarborSeasideStalls")
	var hm_cfg: Dictionary = _contract.get("harbor_market", {}) as Dictionary
	var cfg_stalls: Array = hm_cfg.get("seaside_stalls", []) as Array
	var specs: Array[Dictionary] = []

	if not cfg_stalls.is_empty():
		for item: Variant in cfg_stalls:
			if item is Dictionary:
				specs.append(item as Dictionary)
	else:
		for sd: Dictionary in DEFAULT_SEASIDE_STALLS:
			specs.append(sd.duplicate())

	for s_spec: Dictionary in specs:
		var sid: String = str(s_spec.get("id", "seaside_stall_%d" % _seaside_stall_count))
		var ang_deg: float = float(s_spec.get("ang_deg", 82.6))
		var r: float = float(s_spec.get("r", 108.8))
		var theme: String = str(s_spec.get("theme", "spice"))
		var awning_tex: String = str(s_spec.get("awning", "awning_red_cream"))
		_build_single_seaside_stall(g, sid, ang_deg, r, theme, awning_tex)
		_seaside_stall_count += 1


func _build_single_seaside_stall(
	parent: Node3D,
	sid: String,
	ang_deg: float,
	r: float,
	theme: String,
	awning_tex: String
) -> void:
	var s: Node3D = Node3D.new()
	s.name = "SeasideStall_" + sid
	s.position = _polar_v3(r, ang_deg, HARBOR_Y)
	s.rotation_degrees.y = 270.0 - ang_deg
	parent.add_child(s)

	var half_w: float = 1.45
	var half_d: float = 0.85
	for px: float in [-1.34, 1.34]:
		for pz: float in [-0.74, 0.74]:
			_mats.add_solid_cylinder(s, "Post_%.2f_%.2f" % [px, pz], Vector3(px, -0.04, pz), 0.095, 2.74, "timber_beam_dark", 8, 1.8, Color.WHITE, LAYER_SOLID, true)

	_add_vis_box(s, "StallFrontBeam", Vector3(0.0, 2.48, 0.74), Vector3(2.86, 0.14, 0.14), Vector3.ZERO, "timber_beam_dark", 1.5, Color.WHITE, 0.0, false, true)
	_add_vis_box(s, "StallRearBeam", Vector3(0.0, 2.74, -0.74), Vector3(2.86, 0.14, 0.14), Vector3.ZERO, "timber_beam_dark", 1.5, Color.WHITE, 0.0, false, true)
	_add_vis_box(s, "StallAwningRoof", Vector3(0.0, 2.70, 0.0), Vector3(3.24, 0.10, 2.26), Vector3(14.0, 0.0, 0.0), awning_tex, 1.8, Color.WHITE, 0.0, true, true)

	_mats.add_solid_prop_box(s, "StallCounter", Vector3(0.0, 0.43, 0.16), Vector3(2.24, 0.90, 0.68), Vector3.ZERO, "wood_oak_furniture", 1.8, Color(0.92, 0.82, 0.70), LAYER_SOLID, true)
	_mats.add_solid_prop_box(s, "StallCounterTop", Vector3(0.0, 0.92, 0.18), Vector3(2.34, 0.08, 0.76), Vector3.ZERO, "wood_planks_oak", 1.8, Color(1.02, 0.96, 0.88), LAYER_SOLID, true)
	_mats.add_world_collider_box(s, "StallGuardCore", Vector3(0.0, 1.10, -0.08), Vector3(2.84, 2.20, 1.48), 0.0, LAYER_GUARDRAIL, true)

	var cy: float = 0.96
	var cz: float = 0.18
	if theme == "spice":
		var cols: Array[Color] = [Color(1.08, 0.74, 0.20), Color(0.96, 0.28, 0.22), Color(0.46, 0.78, 0.34)]
		for i: int in range(3):
			_add_blob_prop(s, "StallSpice_%d" % i, Vector3(0.16, 0.11, 0.14), Vector3(-0.62 + float(i) * 0.62, cy + 0.09, cz), "plaster_warm_ochre", cols[i])
	elif theme == "fish":
		_mats.add_solid_prop_box(s, "StallIceBed", Vector3(-0.34, cy + 0.05, cz), Vector3(0.92, 0.10, 0.44), Vector3.ZERO, "curb_stone", 0.9, Color(0.84, 0.96, 1.06), LAYER_SOLID, true)
		for fi: int in range(3):
			_add_blob_prop(s, "StallFish_%d" % fi, Vector3(0.05, 0.04, 0.16), Vector3(-0.56 + float(fi) * 0.22, cy + 0.12, cz), "roof_slate_blue", Color(0.86, 0.98, 1.12))
		_mats.add_solid_prop_box(s, "StallFishCrate", Vector3(0.58, cy + 0.11, cz), Vector3(0.46, 0.22, 0.38), Vector3.ZERO, "market_fruit_crates", 0.9, Color.WHITE, LAYER_SOLID, true)
	elif theme == "fruit":
		_mats.add_solid_prop_box(s, "FruitCrateL", Vector3(-0.56, cy + 0.14, cz), Vector3(0.54, 0.28, 0.44), Vector3.ZERO, "market_fruit_crates", 1.0, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_prop_box(s, "FruitCrateR", Vector3(0.56, cy + 0.14, cz), Vector3(0.54, 0.28, 0.44), Vector3.ZERO, "market_fruit_crates", 1.0, Color(1.04, 0.96, 0.88), LAYER_SOLID, true)
		var citrus_cols: Array[Color] = [Color(1.12, 0.68, 0.18), Color(1.14, 0.96, 0.28), Color(1.08, 0.34, 0.26)]
		for ci: int in range(4):
			_add_blob_prop(s, "Citrus_%d" % ci, Vector3(0.08, 0.08, 0.08), Vector3(-0.18 + float(ci) * 0.12, cy + 0.08, cz), "plaster_warm_ochre", citrus_cols[ci % citrus_cols.size()])
	elif theme == "sail":
		for si: int in range(3):
			_add_lathe_prop(s, "StallCanvas_%d" % si, [Vector2(0.11, 0.0), Vector2(0.11, 0.36)], 8, Vector3(-0.58 + float(si) * 0.58, cy + 0.11, cz - 0.18), "sail_cloth_cream", Color(0.98, 0.95, 0.88), 0.0, Vector3(90.0, 0.0, 0.0))
	else:
		for wi: int in range(2):
			_add_hanging_windbell(s, "StallWindbell_%d" % wi, Vector3(-0.52 + float(wi) * 1.04, 2.34, 0.74), float(wi) * 1.7, 0.70)
		for li: int in range(3):
			var lc0: int = s.get_child_count()
			_Props3D.add_3d_lantern(s, _mats, "StallCurioLantern_%d" % li, Vector3(-0.56 + float(li) * 0.56, cy, cz), 0.28, 0.34, 1.25, true)
			for ci: int in range(lc0, s.get_child_count()):
				_rename_child_meshes_prefix(s.get_child(ci), "Lantern_")

	_add_barrel_prop(s, "FlankBarrelL", Vector3(-(half_w + 0.44), 0.0, 0.0), 0.90, 18.0)
	_mats.add_solid_prop_box(s, "FlankPlanterBoxR", Vector3(half_w + 0.52, 0.24, 0.0), Vector3(0.76, 0.52, 0.64), Vector3.ZERO, "stone_foundation", 1.8, Color(0.94, 0.92, 0.88), LAYER_SOLID, true)
	var sn: Node3D = _Trees3D.add_3d_shrub_flowers(s, _mats, "FlankBloomsR", Vector3(half_w + 0.52, 0.50, 0.0), 0.74, Color(1.12, 0.86, 0.54), ang_deg)
	_upgrade_foliage_to_r29(sn)

	var stall_wpos: Vector3 = _node_world_xf(s).origin
	_record_audit("stall_" + sid, "stall", stall_wpos, Vector3(half_w * 2.0, 2.80, half_d * 2.0), HARBOR_Y, s)


# ---------------------------------------------------------------------------
# 3. 2 Grand Timber Harbor Market Entrance Arches + Overhead Pennant Garlands
# ---------------------------------------------------------------------------
func _build_market_gates_and_garlands() -> void:
	var g: Node3D = _make_group("HarborMarketGatesAndGarlands")

	for gate_spec: Array in [
		["HarborMarketGate_E", 48.2, "crimson_gold"],
		["HarborMarketGate_W", 118.4, "teal_festival"],
	]:
		var gname: String = str(gate_spec[0])
		var ang_deg: float = float(gate_spec[1])
		var ban_style: String = str(gate_spec[2])
		_build_single_market_gate(g, gname, ang_deg, ban_style)
		_gate_arch_count += 1

	var east_garland_pts: Array[Vector3] = [
		_polar_v3(96.9, 48.2, 4.35),
		_polar_v3(95.1, 50.2, 4.30),
		_polar_v3(95.1, 54.0, 4.30),
	]
	_build_overhead_garland_chain(g, "EastGateGarlands", east_garland_pts, 0)

	var main_east_pts: Array[Vector3] = [
		_polar_v3(95.1, 67.8, 4.35),
		_polar_v3(95.1, 72.6, 4.35),
		_polar_v3(95.1, 77.4, 4.35),
		_polar_v3(95.1, 82.2, 4.35),
		_polar_v3(95.1, 87.0, 4.35),
	]
	_build_overhead_garland_chain(g, "EastWingGarlands", main_east_pts, 1, true)

	var west_garland_pts: Array[Vector3] = [
		_polar_v3(95.1, 103.5, 4.35),
		_polar_v3(95.1, 107.8, 4.35),
		_polar_v3(95.1, 112.1, 4.35),
		_polar_v3(95.1, 116.0, 4.35),
		_polar_v3(96.9, 118.4, 4.35),
	]
	_build_overhead_garland_chain(g, "WestWingGarlands", west_garland_pts, 2, true)


func _build_single_market_gate(parent: Node3D, gname: String, ang_deg: float, ban_style: String) -> void:
	var gn: Node3D = Node3D.new()
	gn.name = gname
	parent.add_child(gn)

	var p_in: Vector3 = _polar_v3(93.4, ang_deg, HARBOR_Y)
	var p_out: Vector3 = _polar_v3(100.4, ang_deg, HARBOR_Y)
	var yaw_r: float = -ang_deg + 90.0

	for pspec: Array in [["Inner", p_in], ["Outer", p_out]]:
		var ptag: String = str(pspec[0])
		var pp: Vector3 = pspec[1] as Vector3
		_mats.add_solid_prop_box(gn, "%s_%sPlinth" % [gname, ptag], pp + Vector3(0.0, 0.36, 0.0), Vector3(0.64, 0.80, 0.64), Vector3(0.0, yaw_r, 0.0), "curb_stone", 2.0, Color(0.96, 0.94, 0.90), LAYER_SOLID, true)
		_mats.add_solid_prop_box(gn, "%s_%sTimberPost" % [gname, ptag], pp + Vector3(0.0, 2.45, 0.0), Vector3(0.44, 3.46, 0.44), Vector3(0.0, yaw_r, 0.0), "timber_beam_dark", 2.0, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_prop_box(gn, "%s_%sCapital" % [gname, ptag], pp + Vector3(0.0, 4.10, 0.0), Vector3(0.58, 0.24, 0.58), Vector3(0.0, yaw_r, 0.0), "curb_stone", 1.8, Color(1.00, 0.97, 0.92), LAYER_SOLID, true)
		_record_audit("prop_%s_%s" % [gname.to_lower(), ptag.to_lower()], "prop", pp, Vector3(0.64, 4.22, 0.64), HARBOR_Y, gn)

	var mid_pos: Vector3 = _polar_v3(96.9, ang_deg, HARBOR_Y)
	var beam_root: Node3D = Node3D.new()
	beam_root.name = gname + "_BeamSpan"
	beam_root.position = mid_pos
	beam_root.rotation_degrees.y = yaw_r
	gn.add_child(beam_root)

	_mats.add_solid_prop_box(beam_root, "GateArchMainBeam", Vector3(0.0, 4.44, 0.0), Vector3(0.56, 0.44, 7.80), Vector3.ZERO, "timber_beam_dark", 2.2, Color.WHITE, LAYER_SOLID, true)
	_add_vis_box(beam_root, "GateArchRoofRidge", Vector3(0.0, 4.80, 0.0), Vector3(0.86, 0.28, 8.20), Vector3.ZERO, "roof_terracotta", 2.0, Color(1.02, 0.96, 0.90), 0.0, true, true)
	_add_vis_box(beam_root, "GateCrestSign", Vector3(0.0, 5.20, 0.0), Vector3(0.28, 0.52, 2.20), Vector3.ZERO, "wood_oak_furniture", 1.4, Color(1.04, 0.94, 0.78), 0.10, false, true)

	for sgn_z: float in [-2.65, 2.65]:
		_add_vis_box(beam_root, "GateBraceBeam_%.1f" % sgn_z, Vector3(0.0, 3.88, sgn_z), Vector3(0.26, 0.20, 1.05), Vector3(sgn_z / 2.65 * 40.0, 0.0, 0.0), "timber_beam_dark", 1.4, Color.WHITE, 0.0, false, true)
		var bc0: int = beam_root.get_child_count()
		_Kit30.add_pennant_banner(beam_root, _mats, "GatePennant_%.1f" % sgn_z, Vector3(0.32, 3.05, sgn_z * 0.90), 0.62, 1.15, 90.0, ban_style, true)
		for ci: int in range(bc0, beam_root.get_child_count()):
			_rename_child_meshes_prefix(beam_root.get_child(ci), "Banner_")

	var lc0: int = beam_root.get_child_count()
	_Props3D.add_3d_lantern(beam_root, _mats, "GateCenterLantern", Vector3(0.0, 3.72, 0.0), 0.44, 0.52, 1.55, true)
	for ci2: int in range(lc0, beam_root.get_child_count()):
		_rename_child_meshes_prefix(beam_root.get_child(ci2), "Lantern_")
	_add_hanging_windbell(beam_root, "GateBellL", Vector3(0.0, 4.22, -1.65), ang_deg * 0.05, 0.92)
	_add_hanging_windbell(beam_root, "GateBellR", Vector3(0.0, 4.22, 1.65), ang_deg * 0.05 + 1.1, 0.92)


func _build_overhead_garland_chain(parent: Node3D, prefix: String, pts: Array[Vector3], seed_off: int, add_poles: bool = false) -> void:
	var tex_cycle: Array[String] = ["awning_red_cream", "awning_teal_gold", "awning_blue_cream"]
	if add_poles:
		for pi: int in range(pts.size()):
			var pp: Vector3 = pts[pi]
			_add_vis_box(parent, "%s_EavePost_%d" % [prefix, pi], Vector3(pp.x, 3.68, pp.z), Vector3(0.16, 1.38, 0.16), Vector3.ZERO, "timber_beam_dark", 1.2, Color.WHITE, 0.0, false, true)

	for si: int in range(pts.size() - 1):
		var a: Vector3 = pts[si]
		var b: Vector3 = pts[si + 1]
		var span: Vector3 = b - a
		var dist: float = span.length()
		var n_flags: int = maxi(4, int(round(dist / 1.15)))
		var line_yaw: float = rad_to_deg(atan2(span.x, span.z))
		for fi: int in range(n_flags):
			var t0: float = float(fi) / float(n_flags)
			var t1: float = float(fi + 1) / float(n_flags)
			var p0: Vector3 = a.lerp(b, t0) - Vector3(0.0, sin(t0 * PI) * 0.24, 0.0)
			var p1: Vector3 = a.lerp(b, t1) - Vector3(0.0, sin(t1 * PI) * 0.24, 0.0)
			var seg_mid: Vector3 = (p0 + p1) * 0.5
			var seg_v: Vector3 = p1 - p0
			var pitch: float = rad_to_deg(atan2(-seg_v.y, maxf(0.01, Vector2(seg_v.x, seg_v.z).length())))
			_add_vis_box(parent, "%s_Rope_%d_%d" % [prefix, si, fi], seg_mid, Vector3(0.035, 0.035, seg_v.length() + 0.02), Vector3(pitch, line_yaw, 0.0), "wood_planks_oak", 1.0, Color(0.58, 0.46, 0.34))
			var fpos: Vector3 = a.lerp(b, (t0 + t1) * 0.5) - Vector3(0.0, sin((t0 + t1) * 0.5 * PI) * 0.24, 0.0)
			var f_tex: String = tex_cycle[(fi + si + seed_off) % tex_cycle.size()]
			_add_vis_box(parent, "%s_Pennant_%d_%d" % [prefix, si, fi], fpos + Vector3(0.0, -0.18, 0.0), Vector3(0.04, 0.26, 0.28), Vector3(0.0, line_yaw, 0.0), f_tex, 0.8, Color.WHITE)


# ---------------------------------------------------------------------------
# 4. 7 Warm OmniLight3D Market Lanterns (shadow_enabled = false, range = 13.0)
# ---------------------------------------------------------------------------
func _build_market_lights() -> void:
	var g: Node3D = _make_group("HarborMarketLights")
	var specs: Array[Array] = [
		["MarketLight_GateE",     _polar_v3( 96.9,  48.2, 3.85), 1.90, 0.0],
		["MarketLight_EastSpice", _polar_v3( 96.0,  54.0, 2.85), 1.75, 0.9],
		["MarketLight_EastSilk",  _polar_v3( 96.0,  72.6, 2.85), 1.80, 1.8],
		["MarketLight_EastHerbs", _polar_v3( 96.0,  82.2, 2.85), 1.80, 2.7],
		["MarketLight_WestSail",  _polar_v3( 96.0, 107.8, 2.85), 1.80, 3.6],
		["MarketLight_GateW",     _polar_v3( 96.9, 118.4, 3.85), 1.90, 4.5],
		["MarketLight_PierExit",  Vector3(-14.4, 1.75, 122.2),   1.85, 5.4],
	]
	for ls: Array in specs:
		var ol: OmniLight3D = OmniLight3D.new()
		ol.name = str(ls[0])
		ol.position = ls[1] as Vector3
		ol.light_color = Color("#FFD488")
		ol.light_energy = float(ls[2])
		ol.omni_range = 13.0
		ol.omni_attenuation = 1.20
		ol.shadow_enabled = false
		g.add_child(ol)
		_mats.mark_no_batch(ol)
		_market_lights.append(ol)
		_lantern_flickers.append({"light": ol, "base_energy": float(ls[2]), "phase": float(ls[3])})


# ---------------------------------------------------------------------------
# 5. Harbor Spice Loft Mini-Parkour (ang = 56.0 deg, r = 93.8m) & 2 Chests
# ---------------------------------------------------------------------------
func _build_spice_loft_parkour_and_chests() -> void:
	var pk_root: Node3D = _make_group("parkour_harbor_spice_loft")

	var step0_pos: Vector3 = _polar_v3(94.4, 58.8, 0.70)
	var step1_pos: Vector3 = _polar_v3(94.15, 57.25, 1.40)
	var step2_pos: Vector3 = _polar_v3(94.1, 56.0, 2.10)

	_build_parkour_crate_step(pk_root, "parkour_harbor_spice_loft", 0, step0_pos, Vector2(1.30, 1.30), 90.0 - 58.8, "crate")
	_build_parkour_crate_step(pk_root, "parkour_harbor_spice_loft", 1, step1_pos, Vector2(1.35, 1.35), 90.0 - 57.25, "timber_crate")
	_build_parkour_terrace_step(pk_root, "parkour_harbor_spice_loft", 2, step2_pos, Vector2(1.64, 2.16), 90.0 - 56.0)

	var c1_pos: Vector3 = _polar_v3(93.8, 56.0, 2.10)
	_build_r32_schema_chest(
		"chest_harbor_spice_loft",
		"海港香料阁楼宝箱",
		c1_pos,
		90.0 - 56.0,
		160,
		"harbor_spice_recipe",
		"海港香料秘方"
	)

	var c2_pos: Vector3 = _polar_v3(109.0, 129.5, HARBOR_Y)
	var c2_yaw: float = 270.0 - 129.5 - 32.0
	var nook_root: Node3D = _make_group("WestPierCargoNook")
	nook_root.position = c2_pos
	nook_root.rotation_degrees.y = c2_yaw
	_mats.add_solid_prop_box(nook_root, "WestPierCargoCrateA", Vector3(-1.15, 0.36, -0.25), Vector3(0.84, 0.80, 0.84), Vector3(0.0, 8.0, 0.0), "market_fruit_crates", 1.4, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(nook_root, "WestPierCargoCrateB", Vector3(-1.12, 1.00, -0.24), Vector3(0.58, 0.48, 0.58), Vector3(0.0, -14.0, 0.0), "wood_oak_furniture", 1.2, Color(0.96, 0.90, 0.82), LAYER_SOLID, true)
	_add_barrel_prop(nook_root, "WestPierCargoBarrel", Vector3(1.10, 0.0, -0.35), 0.92, -20.0)
	_record_audit("prop_west_pier_crate_a", "prop", _node_world_xf(nook_root) * Vector3(-1.15, 0.0, -0.25), Vector3(0.84, 0.80, 0.84), HARBOR_Y, nook_root)

	_build_r32_schema_chest(
		"chest_harbor_west_pier",
		"西码头远洋罗盘宝箱",
		c2_pos,
		c2_yaw,
		140,
		"ocean_compass_charm",
		"远洋罗盘护符"
	)


func _build_parkour_crate_step(parent: Node3D, rid: String, idx: int, top_pos: Vector3, sz_xz: Vector2, yaw_d: float, kind: String) -> void:
	var pref: String = "%s_Step%d" % [rid, idx]
	var cap_h: float = 0.14
	var top_y: float = top_pos.y
	var cap_tex: String = "wood_planks_oak" if kind == "timber_crate" else "market_fruit_crates"
	_mats.add_solid_prop_box(parent, pref + "_Walk", Vector3(top_pos.x, top_y - cap_h * 0.5, top_pos.z), Vector3(sz_xz.x, cap_h, sz_xz.y), Vector3(0.0, yaw_d, 0.0), cap_tex, 1.6, Color(1.03, 1.00, 0.94), LAYER_WALKABLE, true)

	var body_top: float = top_y - cap_h - 0.02
	var body_bot: float = HARBOR_Y - 0.04
	var body_h: float = maxf(0.32, body_top - body_bot)
	var body_tex: String = "timber_beam_dark" if kind == "timber_crate" else "wood_oak_furniture"
	_mats.add_solid_prop_box(parent, pref + "_Body", Vector3(top_pos.x, body_bot + body_h * 0.5, top_pos.z), Vector3(sz_xz.x - 0.08, body_h, sz_xz.y - 0.08), Vector3(0.0, yaw_d, 0.0), body_tex, 1.6, Color(0.95, 0.90, 0.84), LAYER_SOLID, true)
	_record_audit("%s_s%d" % [rid, idx], "prop", Vector3(top_pos.x, HARBOR_Y, top_pos.z), Vector3(sz_xz.x, top_y, sz_xz.y), HARBOR_Y, parent)


func _build_parkour_terrace_step(parent: Node3D, rid: String, idx: int, top_pos: Vector3, sz_xz: Vector2, yaw_d: float) -> void:
	var pref: String = "%s_Step%d" % [rid, idx]
	var top_y: float = top_pos.y
	var cap_h: float = 0.20
	_mats.add_solid_prop_box(parent, pref + "_Walk", Vector3(top_pos.x, top_y - cap_h * 0.5, top_pos.z), Vector3(sz_xz.x, cap_h, sz_xz.y), Vector3(0.0, yaw_d, 0.0), "harbor_wood_pier", 1.8, Color(1.03, 1.00, 0.94), LAYER_WALKABLE, true)

	_mats.add_solid_prop_box(parent, pref + "_Frame", Vector3(top_pos.x, top_y - cap_h - 0.11, top_pos.z), Vector3(sz_xz.x - 0.20, 0.22, sz_xz.y - 0.20), Vector3(0.0, yaw_d, 0.0), "timber_beam_dark", 1.8, Color.WHITE, LAYER_SOLID, true)
	var core_bot: float = HARBOR_Y - 0.02
	var core_top: float = top_y - cap_h - 0.24
	var core_h: float = maxf(0.40, core_top - core_bot)
	_mats.add_solid_prop_box(parent, pref + "_CoreCrate", Vector3(top_pos.x, core_bot + core_h * 0.5, top_pos.z), Vector3(sz_xz.x * 0.70, core_h, sz_xz.y * 0.70), Vector3(0.0, yaw_d, 0.0), "market_fruit_crates", 1.6, Color(0.96, 0.91, 0.85), LAYER_SOLID, true)

	var yr: float = deg_to_rad(yaw_d)
	var post_h: float = (top_y - cap_h - 0.03) - (HARBOR_Y - 0.06)
	var post_cy: float = (HARBOR_Y - 0.06) + post_h * 0.5
	var hx: float = sz_xz.x * 0.5 - 0.16
	var hz: float = sz_xz.y * 0.5 - 0.16
	for sx: float in [-hx, hx]:
		for sz: float in [-hz, hz]:
			var wx: float = top_pos.x + sx * cos(yr) + sz * sin(yr)
			var wz: float = top_pos.z - sx * sin(yr) + sz * cos(yr)
			_mats.add_solid_prop_box(parent, "%s_Pier_%.0f_%.0f" % [pref, sx * 10.0, sz * 10.0], Vector3(wx, post_cy, wz), Vector3(0.24, post_h, 0.24), Vector3(0.0, yaw_d, 0.0), "timber_beam_dark", 1.8, Color.WHITE, LAYER_SOLID, true)

	_record_audit("%s_s%d" % [rid, idx], "prop", Vector3(top_pos.x, HARBOR_Y, top_pos.z), Vector3(sz_xz.x, top_y, sz_xz.y), HARBOR_Y, parent)


func _build_r32_schema_chest(
	cid: String,
	cname: String,
	cpos: Vector3,
	cyaw: float,
	reward_gold: int,
	item_id: String,
	item_name: String
) -> void:
	var g: Node3D = _make_group("HarborChest_" + cid)
	var root: Node3D = Node3D.new()
	root.name = cid
	root.position = cpos
	root.rotation_degrees.y = cyaw
	g.add_child(root)
	_mats.mark_no_batch(root)

	_mats.add_solid_prop_box(root, "ChestBase", Vector3(0.0, 0.17, 0.0), Vector3(0.96, 0.34, 0.62), Vector3.ZERO, "wood_oak_furniture", 1.2, Color(0.84, 0.62, 0.40), LAYER_SOLID, false)
	for bx: float in [-0.36, 0.36]:
		_mats.add_solid_prop_box(root, "BrassBand_%.2f" % bx, Vector3(bx, 0.20, 0.0), Vector3(0.08, 0.34, 0.66), Vector3.ZERO, "plaster_warm_ochre", 0.6, Color(1.28, 1.04, 0.42), LAYER_SOLID, false)
	_mats.add_solid_prop_box(root, "BrassLock", Vector3(0.0, 0.28, 0.33), Vector3(0.16, 0.16, 0.05), Vector3.ZERO, "plaster_warm_ochre", 0.5, Color(1.32, 1.08, 0.46), LAYER_SOLID, false)

	var lid_piv: Node3D = Node3D.new()
	lid_piv.name = "LidPivot"
	lid_piv.position = Vector3(0.0, 0.37, -0.31)
	lid_piv.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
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

	var gold_pile_mat: ShaderMaterial = _mats.get_world_mat("plaster_warm_ochre", Vector2.ONE, Color(1.38, 1.12, 0.34), false, false, 1.45, Color(1.0, 0.84, 0.22))
	var ruby_gem_mat: ShaderMaterial = _mats.get_world_mat("plaster_warm_ochre", Vector2.ONE, Color(1.30, 0.22, 0.30), false, false, 1.65, Color(1.0, 0.20, 0.32))
	var sparkle_mat: ShaderMaterial = _mats.get_world_mat("plaster_warm_ochre", Vector2.ONE, Color(1.45, 1.28, 0.55), false, false, 1.90, Color(1.0, 0.92, 0.45))

	var gold_int: Node3D = Node3D.new()
	gold_int.name = "GoldInterior"
	gold_int.visible = false
	root.add_child(gold_int)
	_mats.mark_no_batch(gold_int)
	for gp_spec: Array in [
		["GoldCoinBed",    Vector3( 0.00, 0.452, 0.00), Vector3(0.74, 0.06, 0.38), Vector3.ZERO, false],
		["GoldCoinMoundL", Vector3(-0.16, 0.515, 0.02), Vector3(0.34, 0.06, 0.24), Vector3(6.0, 12.0, 8.0), false],
		["GoldCoinMoundR", Vector3( 0.17, 0.512,-0.02), Vector3(0.30, 0.055, 0.22), Vector3(-5.0, -14.0, -7.0), false],
		["RubyLeft",       Vector3(-0.18, 0.560, 0.06), Vector3(0.11, 0.11, 0.11), Vector3(24.0, 30.0, 18.0), true],
		["RubyRight",      Vector3( 0.18, 0.550,-0.04), Vector3(0.10, 0.10, 0.10), Vector3(-22.0, 42.0, -16.0), true],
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
	gem_mi.mesh = _mats._build_uv_box_mesh(Vector3(0.20, 0.20, 0.20), 0.5, 0.5, _mats.get_world_mat("plaster_warm_ochre", Vector2.ONE, Color(1.38, 1.18, 0.48), false, false, 1.85, Color(1.0, 0.88, 0.36)))
	gem_mi.position = Vector3(0.0, 0.62, 0.0)
	gem_mi.rotation_degrees = Vector3(15.0, 45.0, 15.0)
	gem_mi.visible = false
	gem_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gem_mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	root.add_child(gem_mi)
	_mats.mark_no_batch(gem_mi)

	var sparkles: Array[MeshInstance3D] = []
	for spi: int in range(4):
		var sp_mi: MeshInstance3D = MeshInstance3D.new()
		sp_mi.name = "Sparkle_%d" % spi
		sp_mi.mesh = _mats._build_uv_box_mesh(Vector3(0.075, 0.075, 0.075), 0.5, 0.5, sparkle_mat)
		sp_mi.rotation_degrees = Vector3(45.0, 45.0, 0.0)
		sp_mi.position = Vector3(0.0, 0.60, 0.0)
		sp_mi.visible = false
		sp_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp_mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		root.add_child(sp_mi)
		_mats.mark_no_batch(sp_mi)
		sparkles.append(sp_mi)

	var gl: OmniLight3D = OmniLight3D.new()
	gl.name = "ChestGlowLight"
	gl.position = Vector3(0.0, 0.72, 0.10)
	gl.light_color = Color("#FFE078")
	gl.light_energy = 0.72
	gl.omni_range = 3.8
	gl.shadow_enabled = false
	root.add_child(gl)
	_mats.mark_no_batch(gl)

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
		"reward_gold": reward_gold,
		"gold": reward_gold,
		"reward_item_id": item_id,
		"reward_item_name": item_name,
		"item": item_name,
		"opened": false,
		"lid_pivot": lid_piv,
		"lid_node": lid_piv,
		"glow_light": gl,
		"glow_node": gl,
	}
	_treasure_chests.append(entry)
	_chest_by_id[cid] = entry
	_chest_anim_entries.append({
		"id": cid,
		"lid_pivot": lid_piv,
		"light": gl,
		"gem": gem_mi,
		"gold_interior": gold_int,
		"sparkles": sparkles,
		"cur_deg": 0.0,
		"target_deg": 0.0,
		"opened": false,
		"phase": float(_treasure_chests.size()) * 0.7,
	})
	_record_audit("treasure_" + cid.to_lower(), "prop", cpos, Vector3(1.0, 0.62, 0.66), cpos.y, root)


func _reveal_opened_chest_visuals(ae: Dictionary, snap_instant: bool) -> void:
	var gem_raw: Variant = ae.get("gem", null)
	if gem_raw != null and is_instance_valid(gem_raw) and gem_raw is MeshInstance3D:
		var gem: MeshInstance3D = gem_raw as MeshInstance3D
		gem.visible = true
		if snap_instant:
			gem.position.y = 0.62
	var gold_int_raw: Variant = ae.get("gold_interior", null)
	if gold_int_raw != null and is_instance_valid(gold_int_raw) and gold_int_raw is Node3D:
		var gold_int: Node3D = gold_int_raw as Node3D
		gold_int.visible = true
	var sparkles: Array = ae.get("sparkles", []) as Array
	for si: int in range(sparkles.size()):
		var sp_raw: Variant = sparkles[si]
		if sp_raw != null and is_instance_valid(sp_raw) and sp_raw is MeshInstance3D:
			var sp: MeshInstance3D = sp_raw as MeshInstance3D
			sp.visible = true
			if snap_instant:
				var ft: float = 0.18 + float(si) * 0.21
				var ph: float = float(si) * 1.57
				sp.position = Vector3(cos(ph) * 0.24, 0.52 + ft * 0.68, sin(ph) * 0.16)
				sp.scale = Vector3.ONE * (0.75 + 0.45 * sin(ft * PI))
	var gl_raw: Variant = ae.get("light", null)
	if gl_raw != null and is_instance_valid(gl_raw) and gl_raw is OmniLight3D:
		var gl: OmniLight3D = gl_raw as OmniLight3D
		gl.light_energy = 3.20


# ---------------------------------------------------------------------------
# 6. South Harbor Sea-Voyage Boarding Signpost & Bollard Lantern (CargoPier_Center)
# ---------------------------------------------------------------------------
func _build_sea_voyage_pier_signpost() -> void:
	var g: Node3D = _make_group("HarborSeaVoyagePierPost")
	var post_pos: Vector3 = Vector3(-14.4, PIER_TOP_Y, 122.2)
	var post_yaw: float = -6.0
	var sg: Node3D = Node3D.new()
	sg.name = "VoyageBoardingSignpost"
	sg.position = post_pos
	sg.rotation_degrees.y = post_yaw
	g.add_child(sg)

	_mats.add_solid_prop_box(sg, "VoyageSignPlinth", Vector3(0.0, 0.16, 0.0), Vector3(0.46, 0.36, 0.46), Vector3.ZERO, "curb_stone", 1.5, Color(0.95, 0.93, 0.89), LAYER_SOLID, true)
	_mats.add_solid_cylinder(sg, "VoyageBollardPost", Vector3(0.0, 0.32, 0.0), 0.11, 1.62, "timber_beam_dark", 8, 1.4, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(sg, "VoyageSignPlaque", Vector3(0.28, 1.38, 0.0), Vector3(0.68, 0.42, 0.08), Vector3.ZERO, "wood_oak_furniture", 1.0, Color(0.96, 0.86, 0.70), LAYER_SOLID, true)
	_add_vis_box(sg, "VoyageSignCrest", Vector3(0.28, 1.38, 0.0), Vector3(0.52, 0.26, 0.15), Vector3.ZERO, "awning_blue_cream", 0.8, Color(0.96, 1.02, 1.10), 0.15, false, true)
	_add_vis_box(sg, "VoyageLanternArm", Vector3(-0.14, 1.82, 0.0), Vector3(0.36, 0.09, 0.09), Vector3.ZERO, "timber_beam_dark", 1.0, Color.WHITE, 0.0, false, true)
	var lc0: int = sg.get_child_count()
	_Props3D.add_3d_lantern(sg, _mats, "VoyageBollardLantern", Vector3(-0.26, 1.24, 0.0), 0.38, 0.46, 1.60, true)
	for ci: int in range(lc0, sg.get_child_count()):
		_rename_child_meshes_prefix(sg.get_child(ci), "Lantern_")

	_record_audit("prop_harbor_voyage_signpost", "prop", post_pos, Vector3(0.46, 1.88, 0.46), PIER_TOP_Y, sg)


# ---------------------------------------------------------------------------
# 7. 6 Lively Harbor Market NPCs, 2 Shop Anchors & Sea-Voyage Exit Anchor
# ---------------------------------------------------------------------------
func _register_market_npcs_and_anchors() -> void:
	var spice_shop_pos: Vector3 = _polar_v3(96.9, 50.2, HARBOR_Y)
	var citrus_shop_pos: Vector3 = _polar_v3(109.2, 84.8, HARBOR_Y)

	_shop_anchors = [
		{
			"id": "harbor_spice_bazaar",
			"name": "海港拱廊香料杂货集",
			"title": "海港拱廊香料杂货集 · 远洋香料与旅行补给",
			"service": "item_shop",
			"shop_type": "harbor",
			"npc_id": "harbor_spice_merchant",
			"pos": spice_shop_pos,
			"yaw_deg": 90.0 - 50.2,
			"radius": 2.9,
			"label": "[E] 海港香料杂货集 · 远洋香料与旅行补给",
			"prompt": "[E] 海港香料杂货集 · 远洋香料与旅行补给",
		},
		{
			"id": "harbor_citrus_seaside_stall",
			"name": "海风鲜果点心铺",
			"title": "海风鲜果点心铺 · 海港甜品与果汁补给",
			"service": "item_shop",
			"shop_type": "harbor",
			"npc_id": "harbor_fruit_vendor",
			"pos": citrus_shop_pos,
			"yaw_deg": 270.0 - 84.8,
			"radius": 3.0,
			"label": "[E] 海风鲜果点心铺 · 购买柑橘点心与补给",
			"prompt": "[E] 海风鲜果点心铺 · 购买柑橘点心与补给",
		},
	]

	var patrol_wps: Array[Vector3] = []
	var n_steps: int = 6
	for si: int in range(n_steps + 1):
		patrol_wps.append(_polar_v3(96.4, lerpf(68.2, 88.0, float(si) / float(n_steps)), HARBOR_Y))
	for si2: int in range(n_steps - 1, 0, -1):
		patrol_wps.append(_polar_v3(96.4, lerpf(68.2, 88.0, float(si2) / float(n_steps)), HARBOR_Y))

	var minstrel_pos: Vector3 = _polar_v3(96.4, 82.2, HARBOR_Y)
	var fruit_pos: Vector3 = _polar_v3(109.4, 85.2, HARBOR_Y)
	var sailmaker_pos: Vector3 = _polar_v3(96.4, 107.8, HARBOR_Y)
	var vance_pos: Vector3 = Vector3(-11.75, PIER_TOP_Y, 121.35)

	_npc_anchors = [
		{
			"id": "harbor_spice_merchant", "char_key": "merchant", "name": "香料商 萨姆", "name_zh": "香料商 萨姆",
			"role": "海港香料杂货掌柜", "service": "item_shop", "tier": "0m",
			"pos": spice_shop_pos, "yaw_deg": 90.0 - 50.2,
			"shop_id": "harbor_spice_bazaar", "dialogue_id": "harbor_spice_talk",
			"lines": [
				"欢迎来到 0m 海港拱廊大市集！刚刚卸船的藏红花、姜黄粉和南洋胡椒正摆在橡木柜台上呢。",
				"顺着拱廊一路向西，还有陶瓷、丝绸、草药和碳烤串烧摊位，冒险补给绝对管够！",
			],
		},
		{
			"id": "harbor_fruit_vendor", "char_key": "villager_f", "name": "鲜果姑娘 玛琳", "name_zh": "鲜果姑娘 玛琳",
			"role": "海风鲜果点心摊主", "service": "", "tier": "0m",
			"pos": fruit_pos, "yaw_deg": 270.0 - 85.2,
			"shop_id": "", "dialogue_id": "harbor_fruit_talk",
			"lines": [
				"听海风吹过翡翠海湾，空气里都带着甜柑橘和蜂蜜面包的清香呢！",
				"这些刚摘下的蜜柑和多汁苹果特别解渴，旁边的摊位随时都能挑选点心补给。",
			],
		},
		{
			"id": "harbor_minstrel", "char_key": "bard", "name": "海湾吟游诗人 罗兰", "name_zh": "海湾吟游诗人 罗兰",
			"role": "海港东段街头乐师", "service": "", "tier": "0m",
			"pos": minstrel_pos, "yaw_deg": 90.0 - 82.2,
			"shop_id": "", "dialogue_id": "harbor_minstrel_talk",
			"lines": [
				"浪花拍打着翡翠连廊桥和八角观海亭的节奏，正是海港大市集最动听的伴奏！",
				"站在这条宽阔的石板长廊里弹琴，抬头就能看见彩色布篷和迎风飘扬的彩旗。",
			],
		},
		{
			"id": "harbor_sailmaker", "char_key": "patron_b", "name": "老帆匠 托马斯", "name_zh": "老帆匠 托马斯",
			"role": "西翼帆布缆绳匠师", "service": "", "tier": "0m",
			"pos": sailmaker_pos, "yaw_deg": 90.0 - 107.8,
			"shop_id": "", "dialogue_id": "harbor_sailmaker_talk",
			"lines": [
				"西翼这几家拱廊专做远洋船只的厚帆布、麻绳索具和锻铁船锚修补。",
				"走过西侧市集木拱门还能一路逛到瀑布深潭与西南海湾石灯塔，视野可开阔了！",
			],
		},
		{
			"id": "harbor_stroller_1", "char_key": "villager_f", "name": "采买旅人 菲比", "name_zh": "采买旅人 菲比",
			"role": "海港大市集行人", "service": "", "kind": "patrol", "tier": "0m",
			"pos": patrol_wps[0], "yaw_deg": -68.2,
			"patrol": patrol_wps, "speed": 1.40,
			"line": "石壁拱廊下的草药香、丝绸摊和海湾连廊桥一路连通，在这条海港长街漫步真舒服！",
		},
		{
			"id": "harbor_captain_vance", "char_key": "harold", "name": "晨风号船长 凡斯", "name_zh": "晨风号船长 凡斯",
			"role": "远洋帆船「晨风号」船长", "service": "", "tier": "0m",
			"pos": vance_pos, "yaw_deg": 180.0,
			"shop_id": "", "dialogue_id": "harbor_vance_talk",
			"lines": [
				"哈哈，年轻的冒险者！前方泊在翡翠海湾里的三桅大帆船便是我的「晨风号」！",
				"南港远航登船点已经预留好航道信号灯与木质栈牌，日后随时都能从这里扬帆驶向海外群岛与远方港口！",
			],
		},
	]

	_interact_anchors = [
		{
			"id": "harbor_sea_voyage_exit",
			"kind": "summit_lore",
			"name": "晨风号远航登船口",
			"label": "[E] 乘「晨风号」扬帆出海（预留远航切图出口）",
			"pos": Vector3(-12.9, PIER_TOP_Y, 123.3),
			"radius": 2.9,
			"line": "【南港远航登船口 · 预留切图接口】海风猎猎，三桅帆船「晨风号」正锚泊于翡翠海湾外侧！此处已预留远航切图锚点，待后续航线开启即可乘船前往外海群岛与远方港城。",
		},
		{
			"id": "harbor_bazaar_directory",
			"kind": "tavern",
			"name": "海港拱廊大市集导览牌",
			"label": "[E] 查看 0m 海港拱廊大市集导览",
			"pos": _polar_v3(96.8, 67.8, HARBOR_Y),
			"radius": 2.6,
			"line": "晨风镇 0m 海港拱廊大市集沿半月海湾石壁铺展：东翼汇集香料、冰鲜、烘焙、丝绸、陶器、草药与航海罗盘；西翼专营帆布索具、铁锚修造、炭火串烧与风铃奇珍。",
		},
	]


func _build_harbor_guardrail_reinforcements() -> void:
	var g: Node3D = _make_group("HarborMarketGuardrails")
	var gh: float = 3.40
	var cy: float = HARBOR_Y + gh * 0.5

	# Continuous 0.60m-thick 3.40m-tall LAYER_GUARDRAIL arcs sealing lagoon & quay edges
	# across [-35..-19, 94..102] and [14..42, 97..109] without intruding onto walkways.
	for arc_spec: Array in [
		["LagInW",   97.14,  99.7, 113.5, 6],
		["LagOutW", 108.16,  99.8, 113.5, 5],
		["LagOutE", 108.16,  67.3,  85.8, 6],
		["LagInE",   97.14,  67.4,  92.1, 6],
	]:
		var rad: float = float(arc_spec[1])
		var a0: float = float(arc_spec[2])
		var a1: float = float(arc_spec[3])
		var segs: int = int(arc_spec[4])
		var d_ang: float = (a1 - a0) / float(segs)
		var chord: float = 2.0 * rad * sin(deg_to_rad(absf(d_ang) * 0.5))
		for si: int in range(segs):
			var a_mid: float = a0 + (float(si) + 0.5) * d_ang
			var p_xz: Vector2 = _polar_xz(rad, a_mid)
			_mats.add_world_collider_box(
				g, "HarborMktGuard_%s_%d" % [str(arc_spec[0]), si],
				Vector3(p_xz.x, cy, p_xz.y), Vector3(chord + 0.40, gh, 0.60), -a_mid + 90.0,
				LAYER_GUARDRAIL, true
			)

	for rad_seg: Array in [
		["LagSideE",        67.48,  97.10, 108.36],
		["LagSideW",       113.42,  97.10, 108.36],
		["LagSideSE_Open2", 92.15,  97.10, 103.45],
		["LagSideSE_Outer", 92.15, 107.10, 108.40],
		["LagSideSW_Open2", 99.85,  97.10, 104.10],
		["LagSideSW_Outer", 99.85, 107.70, 108.40],
	]:
		var r_ang: float = float(rad_seg[1])
		var p_a: Vector2 = _polar_xz(float(rad_seg[2]), r_ang)
		var p_b: Vector2 = _polar_xz(float(rad_seg[3]), r_ang)
		var mid: Vector2 = (p_a + p_b) * 0.5
		_mats.add_world_collider_box(
			g, "HarborMktGuard_%s" % str(rad_seg[0]),
			Vector3(mid.x, cy, mid.y), Vector3(float(rad_seg[3]) - float(rad_seg[2]) + 0.44, gh, 0.60), -r_ang,
			LAYER_GUARDRAIL, true
		)

	# Continuous 0.60m-thick 3.40m-tall outer-edge side guardrails along Bridge_HarborLagoon (half_w = 1.80m).
	var gz_pos: Vector3 = Vector3(0.0, 1.20, 104.5)
	var w_dir: Vector3 = Vector3(-11.0 - gz_pos.x, 0.0, 106.4 - gz_pos.z).normalized()
	var e_dir: Vector3 = Vector3(14.0 - gz_pos.x, 0.0, 102.0 - gz_pos.z).normalized()
	var w_end: Vector3 = gz_pos + w_dir * 3.10
	w_end.y = 1.165
	var e_start: Vector3 = gz_pos + e_dir * 3.10
	e_start.y = 1.165
	var spans: Array = [
		["BridgeW", [
			Vector3(-46.0, 0.03, 91.0),
			Vector3(-35.0, 0.65, 97.6),
			Vector3(-23.0, 1.20, 103.0),
			Vector3(-11.0, 2.72, 106.4),
			w_end,
		]],
		["BridgeE", [
			e_start,
			Vector3(14.0, 1.00, 102.0),
			Vector3(28.0, 0.55, 98.0),
			Vector3(42.0, 0.03, 93.0),
		]],
	]
	for sp: Array in spans:
		var tag: String = str(sp[0])
		var pts: Array = sp[1] as Array
		var n_pts: int = pts.size()
		var mit_r: Array[Vector3] = []
		for i: int in range(n_pts):
			var d_prev := Vector2.ZERO
			var d_next := Vector2.ZERO
			if i > 0:
				var p_a0 := pts[i - 1] as Vector3
				var p_a1 := pts[i] as Vector3
				d_prev = Vector2(p_a1.x - p_a0.x, p_a1.z - p_a0.z).normalized()
			if i < n_pts - 1:
				var p_b0 := pts[i] as Vector3
				var p_b1 := pts[i + 1] as Vector3
				d_next = Vector2(p_b1.x - p_b0.x, p_b1.z - p_b0.z).normalized()
			var t_dir: Vector2 = (d_prev + d_next).normalized() if (i > 0 and i < n_pts - 1) else (d_next if i == 0 else d_prev)
			mit_r.append(Vector3(-t_dir.y, 0.0, t_dir.x).normalized())

		for si: int in range(n_pts - 1):
			var p0: Vector3 = pts[si] as Vector3
			var p1: Vector3 = pts[si + 1] as Vector3
			var r0: Vector3 = mit_r[si]
			var r1: Vector3 = mit_r[si + 1]
			var trim0: float = 0.28 if (tag == "BridgeW" and si == 0) else (0.45 if (tag == "BridgeE" and si == 0) else 0.0)
			var trim1: float = 0.45 if (tag == "BridgeW" and si == n_pts - 2) else (0.28 if (tag == "BridgeE" and si == n_pts - 2) else 0.0)
			var d_xz: Vector3 = Vector3(p1.x - p0.x, 0.0, p1.z - p0.z)
			var full_len: float = d_xz.length()
			if full_len <= trim0 + trim1 + 0.5:
				continue
			var t0_frac: float = trim0 / full_len
			var t1_frac: float = 1.0 - (trim1 / full_len)
			var a_pt: Vector3 = p0.lerp(p1, t0_frac)
			var b_pt: Vector3 = p0.lerp(p1, t1_frac)
			var ra_pt: Vector3 = r0.lerp(r1, t0_frac).normalized()
			var rb_pt: Vector3 = r0.lerp(r1, t1_frac).normalized()
			var sub_n: int = 3
			for k: int in range(sub_n):
				var fk0: float = float(k) / float(sub_n)
				var fk1: float = float(k + 1) / float(sub_n)
				var sa: Vector3 = a_pt.lerp(b_pt, fk0)
				var sb: Vector3 = a_pt.lerp(b_pt, fk1)
				var rsa: Vector3 = ra_pt.lerp(rb_pt, fk0).normalized()
				var rsb: Vector3 = ra_pt.lerp(rb_pt, fk1).normalized()
				var over_stair_prom: bool = ((sa.x + sb.x) * 0.5 >= -14.5 and (sa.x + sb.x) * 0.5 <= -7.0)
				var raw_bot: float = minf(sa.y, sb.y) - 0.12
				var bot_y: float = maxf(1.68, raw_bot) if over_stair_prom else raw_bot
				var top_y: float = maxf(sa.y, sb.y) + gh
				var box_h: float = maxf(1.40, top_y - bot_y)
				var box_cy: float = bot_y + box_h * 0.5
				for sgn: float in [-1.0, 1.0]:
					var wa: Vector3 = sa + rsa * (sgn * 2.24)
					var wb: Vector3 = sb + rsb * (sgn * 2.24)
					var wall_pos: Vector3 = Vector3((wa.x + wb.x) * 0.5, box_cy, (wa.z + wb.z) * 0.5)
					var sdx: float = wb.x - wa.x
					var sdz: float = wb.z - wa.z
					var slen: float = sqrt(sdx * sdx + sdz * sdz)
					var yaw_seg: float = rad_to_deg(atan2(-sdz, sdx))
					_mats.add_world_collider_box(
						g, "HarborMktGuard_%s_%d_%d_%d" % [tag, si, k, int(sgn)],
						wall_pos, Vector3(slen + 0.08, box_h, 0.56), yaw_seg,
						LAYER_GUARDRAIL, true
					)
