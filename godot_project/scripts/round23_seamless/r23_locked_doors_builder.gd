extends Node3D
class_name R23LockedDoorsBuilder

## Round 23 Clearly Locked Doors Builder
## Places unmistakable palette_v5 oak door bars, iron brackets, brass padlocks,
## and angled hanging wooden plaques flush onto the front (+Z) door leaves of
## all 11 non-enterable houses in Windbell Town, and exposes proximity queries.

const H := preload("res://scripts/round23_seamless/r23_layout_helpers.gd")
const VoxelTownBuilderScript := preload("res://scripts/voxel_r11/voxel_town_builder.gd")

const EXCLUDED_BUILDINGS := {
	"plaza_house_02": true,        # Morningwind Tavern (seamless interior)
	"plaza_house_04": true,        # East Plaza 2F Balcony House (seamless interior)
	"plaza_house_03": true,        # Weapon Smith Shop (legacy Y=-80m interior)
	"harbor_warehouse_east": true, # Item Alchemy Shop (legacy Y=-80m interior)
	"cliff_gatehouse": true,       # Open archway gatehouse (no door)
}

const TARGET_LOCKED_BUILDINGS := [
	"plaza_house_01",
	"plaza_house_05",
	"plaza_house_06",
	"harbor_mill",
	"harbor_west_inn",
	"harbor_corner_shop",
	"mid_west_stilt",
	"mid_east_ne_house",
	"mid_east_stilt",
	"mid_east_carved",
	"summit_chapel",
]

## Exact front (+Z) doorway leaf positions measured in local building space
## (aligned to place_r21_building's center-XZ / min-Y origin) so hardware sits
## flush against recessed doorways behind porticoes/arcades without floating.
const DOOR_LOCAL_PROFILES := {
	"b_house_01": {"dx": -0.92, "dy": 1.08, "dz": 1.83, "bar_w": 0.84, "trig_z": 2.35, "trig_y": 0.35},
	"b_house_04": {"dx": -0.40, "dy": 1.05, "dz": 2.08, "bar_w": 0.84, "trig_z": 2.55, "trig_y": 0.35},
	"b_house_05": {"dx": -0.15, "dy": 1.08, "dz": 1.24, "bar_w": 0.82, "trig_z": 2.65, "trig_y": 0.35},
	"b_house_06": {"dx": -0.50, "dy": 1.05, "dz": 1.62, "bar_w": 0.82, "trig_z": 2.40, "trig_y": 0.35},
	"b_mill_house": {"dx": -0.20, "dy": 1.08, "dz": 2.42, "bar_w": 0.88, "trig_z": 2.75, "trig_y": 0.35},
	"b_cliff_stilt_a": {"dx": -0.05, "dy": 1.08, "dz": 1.92, "bar_w": 0.84, "trig_z": 2.55, "trig_y": 0.35},
	"b_cliff_carved_b": {"dx": -0.15, "dy": 1.12, "dz": 1.90, "bar_w": 0.82, "trig_z": 2.50, "trig_y": 0.45},
	"b_chapel_summit": {"dx": 0.00, "dy": 1.32, "dz": 4.55, "bar_w": 1.18, "trig_z": 5.45, "trig_y": 0.45},
}

# Strict palette_v5 colors (see tools/voxel_r11/palette_v5.json)
const COL_WALNUT := Color("#643F27")
const COL_OAK_MID := Color("#8F5E36")
const COL_OAK_LIGHT := Color("#B88450")
const COL_STEEL_DARK := Color("#627082")
const COL_IRON_DARK := Color("#525C6B")
const COL_STEEL_MID := Color("#97A6B8")
const COL_BRASS_GOLD := Color("#D7A94A")
const COL_BRASS_AMBER := Color("#DEA04B")
const COL_PLASTER_CREAM := Color("#E6DAC2")
const COL_CRIMSON_SEAL := Color("#C73B35")

var locked_doors: Array[Dictionary] = []
var audit_items: Array[Dictionary] = []

var _visual_root: Node3D = null
var _wood_mesh_inst: MeshInstance3D = null
var _metal_mesh_inst: MeshInstance3D = null


func build(
	spec: Dictionary,
	wall_footprints: Dictionary,
	building_records: Array = [],
	parent_node: Node3D = null
) -> Array[Dictionary]:
	clear()

	var target_parent: Node3D = parent_node if parent_node != null else self
	_visual_root = Node3D.new()
	_visual_root.name = "LockedDoorsHardwareRoot"
	target_parent.add_child(_visual_root)

	var rec_by_id: Dictionary = {}
	for r_v in building_records:
		if r_v is Dictionary:
			var r := r_v as Dictionary
			rec_by_id[str(r.get("id", ""))] = r
	for b_v in (spec.get("buildings", []) as Array):
		if b_v is Dictionary:
			var b := b_v as Dictionary
			var bid := str(b.get("id", ""))
			if not rec_by_id.has(bid):
				rec_by_id[bid] = b

	var fp_buildings := wall_footprints.get("buildings", {}) as Dictionary
	var st_wood := H.begin_st()
	var st_metal := H.begin_st()

	var prev_rec_boxes := H.record_visual_boxes
	H.record_visual_boxes = false
	for bid in TARGET_LOCKED_BUILDINGS:
		if EXCLUDED_BUILDINGS.has(bid):
			continue
		if not rec_by_id.has(bid):
			push_warning("[R23LockedDoorsBuilder] Missing building record for '%s'" % bid)
			continue
		var br := rec_by_id[bid] as Dictionary
		_append_locked_door_for_building(bid, br, fp_buildings, st_wood, st_metal)
	H.record_visual_boxes = prev_rec_boxes

	var wood_mat := VoxelTownBuilderScript.get_shared_procedural_vc_material()
	_wood_mesh_inst = H.commit_st(
		st_wood,
		"LockedDoorsWoodAndPlaques",
		_visual_root,
		wood_mat,
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON,
		GeometryInstance3D.GI_MODE_STATIC
	)

	var metal_mat := StandardMaterial3D.new()
	metal_mat.resource_name = "LockedDoorsIronBrassVCMat"
	metal_mat.vertex_color_use_as_albedo = true
	metal_mat.roughness = 0.44
	metal_mat.metallic = 0.38
	metal_mat.metallic_specular = 0.55
	_metal_mesh_inst = H.commit_st(
		st_metal,
		"LockedDoorsIronAndPadlocks",
		_visual_root,
		metal_mat,
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON,
		GeometryInstance3D.GI_MODE_STATIC
	)

	return get_locked_doors()


func clear() -> void:
	locked_doors.clear()
	audit_items.clear()
	if _visual_root != null and is_instance_valid(_visual_root):
		_visual_root.queue_free()
	_visual_root = null
	_wood_mesh_inst = null
	_metal_mesh_inst = null


func set_world_visible(vis: bool) -> void:
	visible = vis
	if _visual_root != null and is_instance_valid(_visual_root):
		_visual_root.visible = vis


func get_locked_doors() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ld in locked_doors:
		out.append(ld.duplicate(true))
	return out


func get_locked_door_count() -> int:
	return locked_doors.size()


func find_nearest_locked_door(ppos: Vector3, max_radius: float = 2.3, max_dy: float = 1.8) -> Dictionary:
	var best: Dictionary = {}
	var best_d := max_radius
	for ld in locked_doors:
		var trig := ld.get("trigger_world", Vector3.ZERO) as Vector3
		var door_w := ld.get("door_world", trig) as Vector3
		var dy := minf(absf(ppos.y - trig.y), absf(ppos.y - door_w.y))
		if dy >= max_dy:
			continue
		var d_trig := ppos.distance_to(trig)
		var d_door := Vector2(ppos.x - door_w.x, ppos.z - door_w.z).length()
		var dist := minf(d_trig, d_door + 0.15)
		if dist <= best_d:
			best_d = dist
			best = ld.duplicate(true)
			best["dist"] = dist
			best["label"] = "门锁着"
	return best


func _append_locked_door_for_building(
	bid: String,
	br: Dictionary,
	fp_buildings: Dictionary,
	st_wood: SurfaceTool,
	st_metal: SurfaceTool
) -> void:
	var asset_id := str(br.get("asset_id", ""))
	var tier := str(br.get("tier", "+24m"))
	var bpos := Vector3.ZERO
	if br.has("pos") and br["pos"] is Vector3:
		bpos = br["pos"] as Vector3
	else:
		bpos = Vector3(float(br.get("x", 0.0)), float(br.get("y", 0.0)), float(br.get("z", 0.0)))
	var yaw_deg := float(br.get("yaw_deg", 0.0))
	var rot_b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var b_depth := float(br.get("d", 5.4))

	var fp_entry := fp_buildings.get(asset_id, {}) as Dictionary
	var profile: Dictionary = DOOR_LOCAL_PROFILES.get(asset_id, {}) as Dictionary

	var dx := float(profile.get("dx", 0.0))
	var dy := float(profile.get("dy", 1.08))
	var bar_w := float(profile.get("bar_w", 0.84))

	# Query wall_footprints for exterior +Z wall face near door X
	var fp_front_z := _query_front_wall_z_from_footprints(fp_entry, dx, b_depth * 0.5)
	var dz := float(profile.get("dz", fp_front_z))
	var trig_z := float(profile.get("trig_z", maxf(dz + 0.55, fp_front_z + 0.30)))
	var trig_y := float(profile.get("trig_y", 0.35))

	# 1. Heavy dark-oak horizontal door bar / latch (flush against door face)
	var bar_center_l := Vector3(dx, dy, dz + 0.024)
	_emit_box(st_wood, bpos, rot_b, bar_center_l, Basis.IDENTITY, Vector3(bar_w, 0.125, 0.064), COL_WALNUT)
	_emit_box(st_wood, bpos, rot_b, bar_center_l + Vector3(0.0, 0.0, 0.018), Basis.IDENTITY, Vector3(bar_w - 0.14, 0.070, 0.036), COL_OAK_MID)

	# Forged iron brackets + bolts clamping the wooden bar onto the door leaf
	var bracket_off_x := bar_w * 0.36
	for sgn_v in [-1.0, 1.0]:
		var sgn := float(sgn_v)
		var bx_l := dx + sgn * bracket_off_x
		_emit_box(st_metal, bpos, rot_b, Vector3(bx_l, dy, dz + 0.034), Basis.IDENTITY, Vector3(0.075, 0.21, 0.076), COL_STEEL_DARK)
		for by_off_v in [-0.075, 0.075]:
			var by_off := float(by_off_v)
			_emit_box(st_metal, bpos, rot_b, Vector3(bx_l, dy + by_off, dz + 0.074), Basis.IDENTITY, Vector3(0.032, 0.032, 0.022), COL_IRON_DARK)

	# 2. Heavy iron-and-brass padlock hanging prominently from center latch hasp
	var hasp_plate_l := Vector3(dx, dy + 0.01, dz + 0.056)
	_emit_box(st_metal, bpos, rot_b, hasp_plate_l, Basis.IDENTITY, Vector3(0.11, 0.16, 0.036), COL_STEEL_DARK)

	# U-shaped iron shackle looping down from bar center
	var shackle_top_l := Vector3(dx, dy - 0.035, dz + 0.076)
	_emit_box(st_metal, bpos, rot_b, shackle_top_l, Basis.IDENTITY, Vector3(0.12, 0.032, 0.032), COL_STEEL_MID)
	for sgn_v in [-1.0, 1.0]:
		var sgn := float(sgn_v)
		_emit_box(st_metal, bpos, rot_b, Vector3(dx + sgn * 0.044, dy - 0.085, dz + 0.076), Basis.IDENTITY, Vector3(0.032, 0.09, 0.032), COL_STEEL_DARK)

	# Chunky brass padlock body + amber bevel + dark keyhole
	var lock_body_l := Vector3(dx, dy - 0.165, dz + 0.078)
	_emit_box(st_metal, bpos, rot_b, lock_body_l, Basis.IDENTITY, Vector3(0.17, 0.18, 0.068), COL_BRASS_GOLD)
	_emit_box(st_metal, bpos, rot_b, lock_body_l + Vector3(0.0, 0.0, 0.008), Basis.IDENTITY, Vector3(0.13, 0.14, 0.060), COL_BRASS_AMBER)
	_emit_box(st_metal, bpos, rot_b, lock_body_l + Vector3(0.0, 0.012, 0.036), Basis.IDENTITY, Vector3(0.026, 0.048, 0.016), COL_IRON_DARK)
	_emit_box(st_metal, bpos, rot_b, lock_body_l + Vector3(0.0, -0.022, 0.036), Basis.IDENTITY, Vector3(0.040, 0.032, 0.016), COL_IRON_DARK)

	# 3. Small angled wooden hanging plaque mounted cleanly on the upper door leaf
	var hook_l := Vector3(dx, dy + 0.49, dz + 0.024)
	_emit_box(st_metal, bpos, rot_b, hook_l, Basis.IDENTITY, Vector3(0.038, 0.038, 0.046), COL_IRON_DARK)

	var plaque_tilt := Basis(Vector3.BACK, deg_to_rad(7.0))
	var plaque_center_l := Vector3(dx, dy + 0.34, dz + 0.028)
	# Hanging cord from hook to plaque top
	_emit_box(st_metal, bpos, rot_b, Vector3(dx, dy + 0.445, dz + 0.026), plaque_tilt, Vector3(0.022, 0.085, 0.018), COL_STEEL_DARK)
	# Walnut frame + warm parchment-cream board face
	_emit_box(st_wood, bpos, rot_b, plaque_center_l, plaque_tilt, Vector3(0.36, 0.22, 0.034), COL_WALNUT)
	_emit_box(st_wood, bpos, rot_b, plaque_center_l + plaque_tilt * Vector3(0.0, 0.0, 0.012), plaque_tilt, Vector3(0.30, 0.16, 0.022), COL_PLASTER_CREAM)
	# Distinct crimson cross-bar & seal emblem signifying locked/closed
	var slash_a := plaque_tilt * Basis(Vector3.BACK, deg_to_rad(28.0))
	var slash_b := plaque_tilt * Basis(Vector3.BACK, deg_to_rad(-28.0))
	_emit_box(st_wood, bpos, rot_b, plaque_center_l + plaque_tilt * Vector3(0.0, 0.0, 0.022), slash_a, Vector3(0.20, 0.030, 0.014), COL_CRIMSON_SEAL)
	_emit_box(st_wood, bpos, rot_b, plaque_center_l + plaque_tilt * Vector3(0.0, 0.0, 0.022), slash_b, Vector3(0.20, 0.030, 0.014), COL_CRIMSON_SEAL)

	var door_world := bpos + rot_b * Vector3(dx, dy, dz)
	var trigger_world := bpos + rot_b * Vector3(dx, trig_y, trig_z)
	var outward_normal := (rot_b * Vector3(0.0, 0.0, 1.0)).normalized()
	var title_zh := str(fp_entry.get("zh_name", bid))

	var rec := {
		"id": "locked_%s" % bid,
		"building_id": bid,
		"asset_id": asset_id,
		"tier": tier,
		"title": title_zh,
		"door_local": Vector3(dx, dy, dz),
		"door_world": door_world,
		"trigger_world": trigger_world,
		"outward_normal": outward_normal,
		"wall_fp_front_z": fp_front_z,
		"yaw_deg": yaw_deg,
		"radius": 2.3,
	}
	locked_doors.append(rec)
	audit_items.append({
		"id": rec["id"],
		"category": "locked_door",
		"tier": tier,
		"pos": Vector3(trigger_world.x, bpos.y, trigger_world.z),
		"size": Vector3(bar_w, 0.85, 0.35),
		"yaw": yaw_deg,
		"sample_mode": "center",
		"allow_water": false,
	})


func _query_front_wall_z_from_footprints(fp_entry: Dictionary, door_x: float, fallback_z: float) -> float:
	var segs := fp_entry.get("wall_segments", []) as Array
	var best_covering_z := -999.0
	var best_any_z := -999.0
	for seg_v in segs:
		if not (seg_v is Dictionary):
			continue
		var seg := seg_v as Dictionary
		var cx := float(seg.get("cx", 0.0))
		var cz := float(seg.get("cz", 0.0))
		var sx := float(seg.get("sx", 0.0))
		var sz := float(seg.get("sz", 0.0))
		var z_front := cz + sz * 0.5
		if z_front > best_any_z:
			best_any_z = z_front
		if door_x >= cx - sx * 0.5 - 0.15 and door_x <= cx + sx * 0.5 + 0.15:
			if z_front > best_covering_z:
				best_covering_z = z_front
	if best_covering_z > 0.2:
		return best_covering_z
	if best_any_z > 0.2:
		return best_any_z
	return fallback_z


func _emit_box(
	st: SurfaceTool,
	bpos: Vector3,
	rot_b: Basis,
	local_center: Vector3,
	local_basis: Basis,
	sz: Vector3,
	col: Color
) -> void:
	H._add_box_basis(st, sz, bpos + rot_b * local_center, rot_b * local_basis, col)
