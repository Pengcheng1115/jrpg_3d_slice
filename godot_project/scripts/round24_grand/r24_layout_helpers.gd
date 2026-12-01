extends RefCounted
class_name R24LayoutHelpers

## Round 21 Shared Spec Loader, Support-Surface Query Registry, Zero-Scale Building Placer & Mesh Builders.
## Strict rules:
##   - Zero runtime scaling on Round 21 voxel building GLBs (scale = Vector3.ONE always).
##   - All materials/mesh helpers centralized here to avoid duplication across tier builders.

const SPEC_RES_PATH := "res://data/round21/layout_spec_r21.json"
const WALL_FOOTPRINTS_R22_REL := "deliverables/round22/building_wall_footprints_r22.json"
const WALL_FOOTPRINTS_RES_PATH := "res://data/round21/building_wall_footprints.json"
const WALL_FOOTPRINTS_REL := "deliverables/round21/building_wall_footprints.json"
const R22_BUILDINGS_VOX_DIR := "res://assets/round22_polish/buildings_vox"
const VILLAGERS_DIR := "res://assets/round20_stage25/villagers_chibi"
const SHADER_CLIFF_SANDSTONE := "res://shaders/round20_stage3/cliff_sandstone_s3.gdshader"
const SHADER_PLAZA_COBBLE := "res://shaders/round20_stage3/plaza_cobble_s3.gdshader"
const VoxelTownBuilderScript := preload("res://scripts/voxel_r11/voxel_town_builder.gd")

static var record_visual_boxes: bool = false
static var current_box_source: String = ""
static var current_box_offset: Vector3 = Vector3.ZERO
static var current_box_basis: Basis = Basis.IDENTITY
static var recorded_visual_boxes: Array[Dictionary] = []


static func clear_recorded_visual_boxes() -> void:
	recorded_visual_boxes.clear()
	current_box_offset = Vector3.ZERO
	current_box_basis = Basis.IDENTITY


static func record_visual_quad_box(src_tag: String, sz: Vector3, center: Vector3, basis: Basis) -> void:
	if not record_visual_boxes:
		return
	recorded_visual_boxes.append({
		"src": src_tag,
		"center": center,
		"size": sz,
		"basis": basis,
	})


class SupportRegistry:
	var supports: Array[Dictionary] = []

	func clear() -> void:
		supports.clear()

	func add_box(sid: String, center: Vector3, size: Vector3, yaw_deg: float = 0.0, is_water: bool = false) -> void:
		var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
		supports.append({
			"id": sid,
			"kind": "box",
			"center": center,
			"half": size * 0.5,
			"inv_basis": b.inverse(),
			"y_top": center.y + size.y * 0.5,
			"y_bot": center.y - size.y * 0.5,
			"is_water": is_water,
		})

	func add_poly(sid: String, pts_2d: Array[Vector2], y_top: float, y_bot: float) -> void:
		supports.append({
			"id": sid,
			"kind": "poly",
			"pts": pts_2d,
			"y_top": y_top,
			"y_bot": y_bot,
			"is_water": false,
		})

	func add_cylinder(sid: String, center: Vector3, radius: float, height: float) -> void:
		supports.append({
			"id": sid,
			"kind": "cylinder",
			"center": center,
			"radius": radius,
			"y_top": center.y + height * 0.5,
			"y_bot": center.y - height * 0.5,
			"is_water": false,
		})

	func query_top_y(wx: float, wz: float, max_ref_y: float, include_water: bool = false) -> Dictionary:
		var best_y := -9999.0
		var best_id := ""
		var best_water := false
		for sp in supports:
			var is_w := bool(sp["is_water"])
			if is_w and not include_water:
				continue
			var y_top := float(sp["y_top"])
			if y_top > max_ref_y + 0.35:
				continue
			var hit := false
			var kind := str(sp["kind"])
			if kind == "box":
				var c := sp["center"] as Vector3
				var h := sp["half"] as Vector3
				var ib := sp["inv_basis"] as Basis
				var local := ib * Vector3(wx - c.x, 0.0, wz - c.z)
				if absf(local.x) <= h.x + 0.08 and absf(local.z) <= h.z + 0.08:
					hit = true
			elif kind == "cylinder":
				var c := sp["center"] as Vector3
				var r := float(sp["radius"])
				if Vector2(wx - c.x, wz - c.z).length() <= r + 0.08:
					hit = true
			elif kind == "poly":
				if _point_in_poly(Vector2(wx, wz), sp["pts"] as Array[Vector2]):
					hit = true
			if hit and y_top > best_y:
				best_y = y_top
				best_id = str(sp["id"])
				best_water = is_w
		return {"hit": best_y > -9000.0, "y": best_y, "id": best_id, "is_water": best_water}

	static func _point_in_poly(pt: Vector2, poly: Array[Vector2]) -> bool:
		var n := poly.size()
		if n < 3:
			return false
		var inside := false
		var j := n - 1
		for i in range(n):
			var xi := poly[i].x
			var zi := poly[i].y
			var xj := poly[j].x
			var zj := poly[j].y
			if ((zi > pt.y) != (zj > pt.y)) and (pt.x < (xj - xi) * (pt.y - zi) / ((zj - zi) + 1e-9) + xi):
				inside = not inside
			j = i
		return inside


static func load_layout_spec() -> Dictionary:
	var txt := ""
	if FileAccess.file_exists(SPEC_RES_PATH):
		txt = FileAccess.get_file_as_string(SPEC_RES_PATH)
	else:
		var abs_p := ProjectSettings.globalize_path(SPEC_RES_PATH)
		if FileAccess.file_exists(abs_p):
			txt = FileAccess.get_file_as_string(abs_p)
	if txt.is_empty():
		var fallback_p := ProjectSettings.globalize_path("res://").path_join("../deliverables/round21/blueprints/layout_spec_r21.json").simplify_path()
		if FileAccess.file_exists(fallback_p):
			txt = FileAccess.get_file_as_string(fallback_p)
	if txt.is_empty():
		push_error("[R24LayoutHelpers] Failed to load layout_spec_r21.json")
		return {}
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		var spec := parsed as Dictionary
		_apply_r24_grand_tavern_overrides(spec)
		return spec
	return {}


static func _apply_r24_grand_tavern_overrides(spec: Dictionary) -> void:
	# Synced Round 24 Northwest Canyon-Rim Grand Tavern & Plaza house repositionings.
	var buildings := spec.get("buildings", []) as Array
	for b_v in buildings:
		if not (b_v is Dictionary):
			continue
		var b := b_v as Dictionary
		var bid := str(b.get("id", ""))
		if bid == "plaza_house_02":
			b["asset_id"] = "b_grand_tavern_r24"
			b["x"] = -8.7
			b["y"] = 24.0
			b["z"] = -18.2
			b["yaw_deg"] = 44.0
			b["w"] = 13.6
			b["h"] = 9.8
			b["d"] = 12.96
			b["role"] = "广场西北峡谷观景晨风大酒馆与旅社"
		elif bid == "plaza_house_01":
			b["x"] = 3.6
			b["y"] = 24.0
			b["z"] = -26.6
			b["yaw_deg"] = 6.0
		elif bid == "plaza_house_03":
			b["x"] = 14.2
			b["y"] = 24.0
			b["z"] = -25.2
			b["yaw_deg"] = -10.0

	var interactions := spec.get("interactions", {}) as Dictionary
	for d_v in (interactions.get("doors", []) as Array):
		if not (d_v is Dictionary):
			continue
		var d := d_v as Dictionary
		var did := str(d.get("id", ""))
		if did == "door_weapon_smith_shop":
			d["pos"] = [13.63, 24.0, -21.97]
			d["exit_return"] = [13.34, 24.0, -20.34]
			d["exit_yaw"] = -10.0
		elif did == "door_tavern_inn":
			d["pos"] = [-5.06, 24.0, -14.43]
			d["exit_return"] = [-4.06, 24.0, -13.39]
			d["exit_yaw"] = 44.0

	for n_v in (interactions.get("npcs", []) as Array):
		if not (n_v is Dictionary):
			continue
		var n := n_v as Dictionary
		var nid := str(n.get("id", ""))
		if nid == "mia":
			n["x"] = 2.8
			n["y"] = 24.0
			n["z"] = -22.2
			n["yaw_deg"] = 6.0
		elif nid == "guard_rain":
			n["x"] = -2.5
			n["y"] = 24.0
			n["z"] = -10.0
			n["yaw_deg"] = 90.0
			n["patrol"] = [[-2.5, 24.0, -10.0], [11.5, 24.0, -16.0]]


static func load_wall_footprints() -> Dictionary:
	var txt := ""
	var r22_fp_path := ProjectSettings.globalize_path("res://").path_join("..").path_join(WALL_FOOTPRINTS_R22_REL).simplify_path()
	if FileAccess.file_exists(r22_fp_path):
		txt = FileAccess.get_file_as_string(r22_fp_path)
	if txt.is_empty() and FileAccess.file_exists("res://data/round22/building_wall_footprints_r22.json"):
		txt = FileAccess.get_file_as_string("res://data/round22/building_wall_footprints_r22.json")
	if txt.is_empty() and FileAccess.file_exists(WALL_FOOTPRINTS_RES_PATH):
		txt = FileAccess.get_file_as_string(WALL_FOOTPRINTS_RES_PATH)
	if txt.is_empty():
		var abs_p := ProjectSettings.globalize_path(WALL_FOOTPRINTS_RES_PATH)
		if FileAccess.file_exists(abs_p):
			txt = FileAccess.get_file_as_string(abs_p)
	if txt.is_empty():
		var fp_path := ProjectSettings.globalize_path("res://").path_join("..").path_join(WALL_FOOTPRINTS_REL).simplify_path()
		if FileAccess.file_exists(fp_path):
			txt = FileAccess.get_file_as_string(fp_path)
	if txt.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


static func deck_to_poly(deck: Dictionary) -> Array[Vector2]:
	var kind := str(deck.get("kind", "rect"))
	if kind == "rect":
		var x0 := float(deck["x0"])
		var x1 := float(deck["x1"])
		var z0 := float(deck["z0"])
		var z1 := float(deck["z1"])
		return [Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]
	elif kind == "oriented_rect":
		var cx := float(deck["cx"])
		var cz := float(deck["cz"])
		var hw := float(deck["w"]) * 0.5
		var hd := float(deck["d"]) * 0.5
		var rad := deg_to_rad(float(deck.get("yaw_deg", 0.0)))
		var b := Basis(Vector3.UP, rad)
		var ax := Vector2((b * Vector3(hw, 0, 0)).x, (b * Vector3(hw, 0, 0)).z)
		var az := Vector2((b * Vector3(0, 0, hd)).x, (b * Vector3(0, 0, hd)).z)
		var c := Vector2(cx, cz)
		return [c - ax - az, c + ax - az, c + ax + az, c - ax + az]
	elif kind == "poly":
		var out: Array[Vector2] = []
		for p_v in (deck.get("points", []) as Array):
			var p := p_v as Array
			out.append(Vector2(float(p[0]), float(p[1])))
		return out
	return []


static func place_r21_building(
	parent: Node3D,
	bspec: Dictionary,
	support_reg: SupportRegistry,
	st_stone: SurfaceTool,
	st_wood: SurfaceTool,
	solid_specs: Array[Dictionary],
	audit_items: Array[Dictionary]
) -> Dictionary:
	var bid := str(bspec["id"])
	var asset_id := str(bspec["asset_id"])
	var tier := str(bspec["tier"])
	var glb_path := str(bspec["glb_path"])
	var r22_glb_res := "%s/%s_r22_vox.glb" % [R22_BUILDINGS_VOX_DIR, asset_id]
	var r22_glb_abs := ProjectSettings.globalize_path(r22_glb_res)
	if ResourceLoader.exists(r22_glb_res) or FileAccess.file_exists(r22_glb_abs):
		glb_path = r22_glb_res
	var bx := float(bspec["x"])
	var by := float(bspec["y"])
	var bz := float(bspec["z"])
	var yaw_deg := float(bspec["yaw_deg"])
	var w := float(bspec["w"])
	var h := float(bspec["h"])
	var d := float(bspec["d"])
	var fmode := str(bspec.get("foundation_mode", "flush"))

	var inst := load_glb_node(glb_path)
	var loaded := (inst != null)
	var measured_size := Vector3(w, h, d)
	if inst != null:
		inst.name = "R21Bld_%s" % bid
		# HARD RULE: Zero runtime scaling on Round 21 voxel building GLBs!
		inst.scale = Vector3.ONE
		inst.rotation_degrees.y = yaw_deg
		parent.add_child(inst)
		prepare_route_b_instance(inst)
		set_gi_mode_recursive(inst, GeometryInstance3D.GI_MODE_STATIC)
		var aabb := compute_node_aabb(inst)
		measured_size = aabb.size
		var center_off := Vector3(aabb.position.x + aabb.size.x * 0.5, aabb.position.y, aabb.position.z + aabb.size.z * 0.5)
		var rot_b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
		inst.position = Vector3(bx, by, bz) - rot_b * center_off
	else:
		push_warning("[R24LayoutHelpers] Missing R21 building GLB '%s'; deferring until vox-rescaler completes" % glb_path)

	# Auto-grounding: inspect 4 rotated corners + center against support registry
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var sample_locals: Array[Vector2] = [
		Vector2(-w * 0.5, -d * 0.5),
		Vector2(w * 0.5, -d * 0.5),
		Vector2(w * 0.5, d * 0.5),
		Vector2(-w * 0.5, d * 0.5),
		Vector2.ZERO,
	]
	var max_gap := 0.0
	var min_sup_y := by
	var corner_gaps: Array[Dictionary] = []
	for si in range(sample_locals.size()):
		var loc := sample_locals[si]
		var wpt := Vector3(bx, by, bz) + b * Vector3(loc.x, 0.0, loc.y)
		var q := support_reg.query_top_y(wpt.x, wpt.z, by + 0.15, false)
		var sup_y := float(q["y"]) if bool(q["hit"]) else (by - 12.0)
		var gap := by - sup_y
		max_gap = maxf(max_gap, gap)
		min_sup_y = minf(min_sup_y, sup_y)
		corner_gaps.append({"pt_idx": si, "wx": wpt.x, "wz": wpt.z, "sup_y": sup_y, "gap": gap, "sup_id": str(q["id"])})

	var generated_foundation := "none"
	var foundation_bot_y := by
	if fmode == "stilt":
		# Heavy timber stilts + diagonal braces buried >= 0.65m into supporting deck/cliff
		var bot_y := minf(by - 0.65, min_sup_y - 0.65)
		foundation_bot_y = bot_y
		var beam_h := 0.26
		var post_top_y := by - beam_h
		var post_bot_y := minf(bot_y + 0.32, post_top_y - 0.24)
		var stilt_h := maxf(0.24, post_top_y - post_bot_y)
		var stilt_cy := post_bot_y + stilt_h * 0.5
		generated_foundation = "stilt"
		var post_xs := [-w * 0.40, 0.0, w * 0.40]
		var post_zs := [-d * 0.38, d * 0.38]
		_add_box_local(st_wood, Vector3(w * 0.96, beam_h, d * 0.94), Vector3(bx, by - beam_h * 0.5, bz), yaw_deg, Color("#6D482B"))
		for px_l in post_xs:
			for pz_l in post_zs:
				var post_w := Vector3(bx, stilt_cy, bz) + b * Vector3(px_l, 0.0, pz_l)
				_add_box_local(st_wood, Vector3(0.28, stilt_h, 0.28), post_w, yaw_deg, Color("#563820"))
				_add_box_local(st_stone, Vector3(0.44, 0.36, 0.44), Vector3(post_w.x, bot_y + 0.14, post_w.z), yaw_deg, Color("#968875"))
			var p_back := Vector3(bx, bot_y + 0.36, bz) + b * Vector3(px_l, 0.0, -d * 0.34)
			var p_front := Vector3(bx, by - 0.28, bz) + b * Vector3(px_l, 0.0, d * 0.34)
			add_timber_diagonal_strut(st_wood, p_back, p_front, 0.20, Color("#5A3B22"))
		support_reg.add_box("Fnd_%s" % bid, Vector3(bx, (by + bot_y) * 0.5, bz), Vector3(w * 0.96, by - bot_y, d * 0.94), yaw_deg)
	elif fmode == "plinth" or max_gap > 0.08:
		var bot_y := minf(by - 0.70, min_sup_y - 0.70)
		foundation_bot_y = bot_y
		var pl_h := maxf(0.80, by - bot_y)
		var pl_cy := bot_y + pl_h * 0.5
		generated_foundation = "plinth"
		if asset_id == "b_cliff_gatehouse_c":
			# Split plinth under Left & Right gatehouse towers so central 4.4m archway stays open!
			var clear_w := float(bspec.get("archway_clear_w_m", 4.4))
			var tw := (w - clear_w) * 0.5
			var off := (clear_w + tw) * 0.5
			for sgn in [-1.0, 1.0]:
				var tc := Vector3(bx, pl_cy, bz) + b * Vector3(sgn * off, 0.0, 0.0)
				_add_box_local(st_stone, Vector3(tw + 0.15, pl_h, d + 0.15), tc, yaw_deg, Color("#968875"))
				support_reg.add_box("Fnd_%s_%d" % [bid, int(sgn)], tc, Vector3(tw + 0.15, pl_h, d + 0.15), yaw_deg)
				solid_specs.append({"id": "Fnd_%s_%d" % [bid, int(sgn)], "tier": tier, "shape": "box", "pos": tc, "size": Vector3(tw + 0.15, pl_h, d + 0.15), "yaw": yaw_deg, "register_entity": false})
		else:
			_add_box_local(st_stone, Vector3(w + 0.18, pl_h, d + 0.18), Vector3(bx, pl_cy, bz), yaw_deg, Color("#988B78"))
			support_reg.add_box("Fnd_%s" % bid, Vector3(bx, pl_cy, bz), Vector3(w + 0.18, pl_h, d + 0.18), yaw_deg)
			solid_specs.append({"id": "Fnd_%s" % bid, "tier": tier, "shape": "box", "pos": Vector3(bx, pl_cy, bz), "size": Vector3(w + 0.18, pl_h, d + 0.18), "yaw": yaw_deg, "register_entity": false})
	else:
		# Flush: ensure crisp stone sill footing buried 0.20m into deck so zero hairline seam
		generated_foundation = "flush_sill"
		foundation_bot_y = by
		_add_box_local(st_stone, Vector3(w + 0.06, 0.24, d + 0.06), Vector3(bx, by - 0.10, bz), yaw_deg, Color("#988B78"))
		support_reg.add_box("Fnd_%s" % bid, Vector3(bx, by - 0.10, bz), Vector3(w + 0.06, 0.24, d + 0.06), yaw_deg)

	var b_record := {
		"id": bid,
		"asset_id": asset_id,
		"tier": tier,
		"glb_path": glb_path,
		"loaded": loaded,
		"pos": Vector3(bx, by, bz),
		"yaw_deg": yaw_deg,
		"w": w,
		"h": h,
		"d": d,
		"measured_size": [snappedf(measured_size.x, 0.001), snappedf(measured_size.y, 0.001), snappedf(measured_size.z, 0.001)],
		"scale": [1.0, 1.0, 1.0],
		"foundation_mode": fmode,
		"generated_foundation": generated_foundation,
		"foundation_bot_y": foundation_bot_y,
		"max_pre_ground_gap_m": snappedf(max_gap, 0.001),
		"node": inst,
	}
	audit_items.append({
		"id": "bld_" + bid,
		"category": "building",
		"tier": tier,
		"pos": Vector3(bx, by, bz),
		"size": Vector3(w, h, d),
		"yaw": yaw_deg,
		"sample_mode": "corners_and_center",
		"allow_water": false,
		"generated_foundation": generated_foundation,
		"foundation_bot_y": foundation_bot_y,
		"is_gatehouse": asset_id == "b_cliff_gatehouse_c",
		"archway_clear_w": float(bspec.get("archway_clear_w_m", 4.4)),
	})
	return b_record


static func build_walkable_shop_awning(
	st_wood: SurfaceTool,
	shop_spec: Dictionary,
	prop_specs: Array[Dictionary],
	audit_items: Array[Dictionary]
) -> MeshInstance3D:
	var sid := str(shop_spec["id"])
	var tier := str(shop_spec["tier"])
	var pos := Vector3(float(shop_spec["x"]), float(shop_spec["y"]), float(shop_spec["z"]))
	var yaw := float(shop_spec.get("yaw_deg", 0.0))
	var az: Dictionary = shop_spec.get("awning_walkable_zone", {}) as Dictionary
	var aw_w := float(az.get("w", 3.4))
	var aw_d := float(az.get("d", 2.8))
	var csz: Array = shop_spec.get("counter_size", [2.6, 1.0]) as Array
	var cw := float(csz[0])
	var cd := float(csz[1])

	var cols := [Color("#C6382B"), Color("#EFE4CE")]
	if "weapon" in str(shop_spec.get("service", "")):
		cols = [Color("#2E8668"), Color("#EFE4CE")]
	elif tier == "0m":
		cols = [Color("#2E6BA8"), Color("#EFE4CE")]

	var st_aw := begin_st()
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	var col_post := Color("#5A3B22")
	var post_h := 2.46 # >= 2.35m clear canopy height!
	var hx := aw_w * 0.5 - 0.12
	var hz := aw_d * 0.5 - 0.12

	# 4 slim cylindrical corner posts (radius <= 0.14m) strictly at outer corners so interior under canopy is walkable
	for px_l in [-hx, hx]:
		for pz_l in [-hz, hz]:
			var post_p := pos + b * Vector3(px_l, post_h * 0.5, pz_l)
			_add_box_local(st_aw, Vector3(0.14, post_h, 0.14), post_p, yaw, col_post)
			prop_specs.append({
				"id": "%s_Post_%.1f_%.1f" % [sid, px_l, pz_l],
				"tier": tier,
				"shape": "cylinder",
				"radius": 0.10,
				"height": post_h,
				"pos": post_p,
				"yaw": yaw,
				"register_entity": true,
			})

	# Striped canopy overhead at y = 2.48..2.66m (above 2.35m clearance, NO collider at player height!)
	var stripes := 7
	var sw := (aw_w + 0.24) / float(stripes)
	for si in range(stripes):
		var sx := -(aw_w + 0.24) * 0.5 + (float(si) + 0.5) * sw
		var sc: Color = cols[0] if si % 2 == 0 else cols[1]
		_add_box_basis(
			st_aw,
			Vector3(sw - 0.004, 0.16, aw_d + 0.26),
			pos + b * Vector3(sx, post_h + 0.08, 0.0),
			b * Basis(Vector3.RIGHT, deg_to_rad(6.0)),
			sc
		)

	# Counter tucked slightly toward -Z back of stall, leaving front walkway under awning wide open
	var counter_local := Vector3(0.0, 0.38, -aw_d * 0.18)
	var counter_pos := pos + b * counter_local
	_add_box_local(st_aw, Vector3(cw, 0.76, cd), counter_pos, yaw, Color("#8D5F38"))
	_add_box_local(st_aw, Vector3(cw + 0.08, 0.08, cd + 0.08), pos + b * (counter_local + Vector3(0.0, 0.40, 0.0)), yaw, Color("#A87446"))
	# Rich colorful market goods on counter: bread loaves, fruit baskets, rolled cloth bolts & ceramic jars
	_add_box_local(st_aw, Vector3(0.55, 0.22, 0.42), pos + b * (counter_local + Vector3(-0.58, 0.52, 0.0)), yaw + 6.0, Color("#D84A38"))
	_add_box_local(st_aw, Vector3(0.55, 0.22, 0.42), pos + b * (counter_local + Vector3(0.58, 0.52, 0.0)), yaw - 8.0, Color("#E5B842"))
	_add_box_local(st_aw, Vector3(0.36, 0.16, 0.24), pos + b * (counter_local + Vector3(-0.08, 0.50, 0.08)), yaw + 14.0, Color("#D89444"))
	_add_box_local(st_aw, Vector3(0.28, 0.16, 0.28), pos + b * (counter_local + Vector3(-0.12, 0.62, -0.08)), yaw - 10.0, Color("#569E3E"))
	_add_box_local(st_aw, Vector3(0.22, 0.34, 0.22), pos + b * (counter_local + Vector3(0.20, 0.58, 0.05)), yaw, Color("#B85838"))
	_add_box_local(st_aw, Vector3(0.46, 0.16, 0.18), pos + b * (counter_local + Vector3(-0.56, 0.66, 0.02)), yaw - 12.0, Color("#3074B8"))

	var proc_mat := VoxelTownBuilderScript.get_shared_procedural_vc_material()
	var mi := MeshInstance3D.new()
	mi.name = "AwningStall_%s" % sid
	mi.mesh = st_aw.commit()
	mi.material_override = proc_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	st_wood.get_class() # keep parameter typed cleanly

	prop_specs.append({
		"id": "%s_Counter" % sid,
		"tier": tier,
		"shape": "box",
		"pos": counter_pos,
		"size": Vector3(cw + 0.08, 0.86, cd + 0.08),
		"yaw": yaw,
		"occluder_meshes": [mi],
	})
	audit_items.append({
		"id": "stall_" + sid,
		"category": "shop_awning",
		"tier": tier,
		"pos": pos,
		"size": Vector3(aw_w, post_h, aw_d),
		"yaw": yaw,
		"sample_mode": "corners_and_center",
		"allow_water": false,
	})
	return mi


static func add_crate_barrel_cluster(
	st_wood: SurfaceTool,
	pos: Vector3,
	yaw_deg: float,
	tier: String,
	cid: String,
	prop_specs: Array[Dictionary],
	audit_items: Array[Dictionary]
) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	_add_box_local(st_wood, Vector3(0.56, 0.70, 0.56), pos + Vector3(0.0, 0.35, 0.0), yaw_deg, Color("#7A5030"))
	_add_box_local(st_wood, Vector3(0.60, 0.10, 0.60), pos + Vector3(0.0, 0.54, 0.0), yaw_deg, Color("#3E342E"))
	_add_box_local(st_wood, Vector3(0.54, 0.46, 0.50), pos + b * Vector3(0.64, 0.23, 0.12), yaw_deg + 14.0, Color("#96643C"))
	_add_box_local(st_wood, Vector3(0.46, 0.38, 0.42), pos + b * Vector3(-0.56, 0.19, 0.18), yaw_deg - 12.0, Color("#D8C6A2"))
	prop_specs.append({"id": cid, "tier": tier, "shape": "box", "pos": pos + Vector3(0.0, 0.36, 0.0), "size": Vector3(1.55, 0.74, 0.86), "yaw": yaw_deg})
	audit_items.append({"id": cid, "category": "crate_barrel", "tier": tier, "pos": pos, "size": Vector3(1.55, 0.74, 0.86), "yaw": yaw_deg, "sample_mode": "center", "allow_water": false})


static func add_wooden_pole_lantern(
	st_wood: SurfaceTool,
	st_flame_outer: SurfaceTool,
	st_flame_core: SurfaceTool,
	props_root: Node3D,
	base_pos: Vector3,
	tier: String,
	lid: String,
	spawn_light: bool,
	prop_specs: Array[Dictionary],
	audit_items: Array[Dictionary]
) -> void:
	_add_box(st_wood, Vector3(0.16, 2.45, 0.16), base_pos + Vector3(0.0, 1.22, 0.0), 0.0, Color("#4D321E"))
	_add_box(st_wood, Vector3(0.48, 0.12, 0.12), base_pos + Vector3(0.24, 2.40, 0.0), 0.0, Color("#4D321E"))
	_add_box(st_flame_outer, Vector3(0.22, 0.28, 0.22), base_pos + Vector3(0.36, 2.18, 0.0), 0.0, Color("#FFA834"))
	_add_box(st_flame_core, Vector3(0.13, 0.18, 0.13), base_pos + Vector3(0.36, 2.18, 0.0), 0.0, Color("#FFF4B8"))
	prop_specs.append({"id": lid, "tier": tier, "shape": "cylinder", "radius": 0.20, "height": 2.5, "pos": base_pos + Vector3(0.0, 1.25, 0.0), "yaw": 0.0})
	audit_items.append({"id": lid, "category": "lamp", "tier": tier, "pos": base_pos, "size": Vector3(0.3, 2.5, 0.3), "yaw": 0.0, "sample_mode": "center", "allow_water": false})
	if spawn_light and props_root != null:
		var omni := OmniLight3D.new()
		omni.name = "Omni_" + lid
		omni.position = base_pos + Vector3(0.36, 2.18, 0.0)
		omni.light_color = Color("#FFAA3C")
		omni.light_energy = 1.55
		omni.omni_range = 7.2
		omni.omni_attenuation = 1.4
		omni.shadow_enabled = false
		omni.distance_fade_enabled = true
		omni.distance_fade_begin = 36.0
		omni.distance_fade_length = 14.0
		props_root.add_child(omni)


static func create_cliff_sandstone_material() -> Material:
	var csh := load(SHADER_CLIFF_SANDSTONE) as Shader
	if csh != null:
		var csm := ShaderMaterial.new()
		csm.shader = csh
		return csm
	return VoxelTownBuilderScript.get_shared_procedural_vc_material()


static func create_masonry_material() -> Material:
	var csh := load(SHADER_CLIFF_SANDSTONE) as Shader
	if csh != null:
		var msm := ShaderMaterial.new()
		msm.shader = csh
		msm.set_shader_parameter("strata_contrast", 0.09)
		msm.set_shader_parameter("strata_scale_y", 1.75)
		msm.set_shader_parameter("relief_strength", 0.16)
		msm.set_shader_parameter("warm_lit_ochre", Color("#C2B49F"))
		msm.set_shader_parameter("warm_mid_ochre", Color("#AA9C87"))
		msm.set_shader_parameter("deep_amber_rock", Color("#877966"))
		return msm
	return VoxelTownBuilderScript.get_shared_procedural_vc_material()


static func create_cobble_material(
	fountain_xz: Vector2 = Vector2(999.0, 999.0),
	west_moss_x: float = -999.0,
	bal_pts: Array[Vector2] = []
) -> Material:
	var qsh := load(SHADER_PLAZA_COBBLE) as Shader
	if qsh != null:
		var qsm := ShaderMaterial.new()
		qsm.shader = qsh
		qsm.set_shader_parameter("fountain_center_xz", fountain_xz)
		qsm.set_shader_parameter("fountain_ring_inner_r", 2.35)
		qsm.set_shader_parameter("fountain_ring_outer_r", 6.80)
		qsm.set_shader_parameter("west_moss_x", west_moss_x)
		qsm.set_shader_parameter("west_moss_band", 1.8)
		if bal_pts.size() >= 4:
			qsm.set_shader_parameter("balustrade_p0", bal_pts[0])
			qsm.set_shader_parameter("balustrade_p1", bal_pts[1])
			qsm.set_shader_parameter("balustrade_p2", bal_pts[2])
			qsm.set_shader_parameter("balustrade_p3", bal_pts[3])
		else:
			qsm.set_shader_parameter("stone_warm_a", Color("#AA9A84"))
			qsm.set_shader_parameter("stone_warm_b", Color("#C0B29C"))
			qsm.set_shader_parameter("stone_weathered", Color("#887A66"))
			qsm.set_shader_parameter("mortar_color", Color("#564638"))
			qsm.set_shader_parameter("balustrade_p0", Vector2(999.0, 999.0))
			qsm.set_shader_parameter("balustrade_p1", Vector2(999.0, 999.0))
			qsm.set_shader_parameter("balustrade_p2", Vector2(999.0, 999.0))
			qsm.set_shader_parameter("balustrade_p3", Vector2(999.0, 999.0))
		return qsm
	return create_masonry_material()


static func load_glb_node(res_path: String) -> Node3D:
	if res_path.is_empty():
		return null
	if ResourceLoader.exists(res_path):
		var packed := ResourceLoader.load(res_path) as PackedScene
		if packed != null:
			var inst := packed.instantiate()
			if inst is Node3D:
				return inst as Node3D
			if inst != null:
				inst.queue_free()
	var abs_p := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_p):
		var gltf := GLTFDocument.new()
		var state := GLTFState.new()
		if gltf.append_from_file(abs_p, state) == OK:
			var gen := gltf.generate_scene(state)
			if gen is Node3D:
				return gen as Node3D
			if gen != null:
				gen.queue_free()
	return null


static func prepare_route_b_instance(root: Node3D) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			if mi.mesh != null:
				for si in range(mi.mesh.get_surface_count()):
					var mat := mi.get_active_material(si)
					if mat is StandardMaterial3D:
						var sm := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
						sm.albedo_color = Color(sm.albedo_color.r * 0.98, sm.albedo_color.g * 1.04, sm.albedo_color.b * 1.11, sm.albedo_color.a)
						sm.roughness = maxf(sm.roughness, 0.86)
						sm.metallic = minf(sm.metallic, 0.05)
						sm.metallic_specular = minf(sm.metallic_specular, 0.14)
						sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
						mi.set_surface_override_material(si, sm)
		for ch in cur.get_children():
			stack.append(ch)


static func compute_node_aabb(root: Node3D) -> AABB:
	var result := AABB()
	var has_any := false
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				var aabb := mi.mesh.get_aabb()
				var xf := Transform3D.IDENTITY
				var p: Node = mi
				while p != null and p != root:
					if p is Node3D:
						xf = (p as Node3D).transform * xf
					p = p.get_parent()
				for i in range(8):
					var pt := xf * aabb.get_endpoint(i)
					if not has_any:
						result = AABB(pt, Vector3.ZERO)
						has_any = true
					else:
						result = result.expand(pt)
		for ch in cur.get_children():
			stack.append(ch)
	return result


static func snap_node_min_y_to_zero(inst: Node3D) -> void:
	var aabb := compute_node_aabb(inst)
	if aabb.size.y > 0.01:
		inst.position.y -= aabb.position.y * inst.scale.y


static func set_gi_mode_recursive(root: Node, gi_mode: GeometryInstance3D.GIMode) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		if cur is MeshInstance3D:
			(cur as MeshInstance3D).gi_mode = gi_mode
		for ch in cur.get_children():
			stack.append(ch)


static func tint_subtree_albedo(root: Node, mult: Color) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				for si in range(mi.mesh.get_surface_count()):
					var mat := mi.get_active_material(si)
					if mat is StandardMaterial3D:
						var sm := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
						sm.albedo_color = Color(sm.albedo_color.r * mult.r, sm.albedo_color.g * mult.g, sm.albedo_color.b * mult.b, sm.albedo_color.a)
						mi.set_surface_override_material(si, sm)
		for ch in cur.get_children():
			stack.append(ch)


static func load_texture_safe(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var tex := ResourceLoader.load(res_path) as Texture2D
		if tex != null:
			return tex
	var abs_p := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_p):
		var img := Image.load_from_file(abs_p)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


static func find_villager_glb(prefix: String) -> String:
	var abs_dir := ProjectSettings.globalize_path(VILLAGERS_DIR)
	if DirAccess.dir_exists_absolute(abs_dir):
		var d := DirAccess.open(abs_dir)
		if d != null:
			var matches: Array[String] = []
			d.list_dir_begin()
			var fname := d.get_next()
			while fname != "":
				if not d.current_is_dir() and fname.ends_with(".glb") and fname.begins_with(prefix):
					matches.append(fname)
				fname = d.get_next()
			d.list_dir_end()
			matches.sort()
			if not matches.is_empty():
				return VILLAGERS_DIR.path_join(matches[0])
	return ""


static func place_prop_glb(
	res_path: String,
	node_name: String,
	pos: Vector3,
	yaw_deg: float,
	scale_uni: float,
	parent: Node3D,
	cast_shadow: bool,
	sink_y: float = 0.0
) -> Node3D:
	var inst := load_glb_node(res_path)
	if inst == null:
		return null
	inst.name = node_name
	inst.position = pos
	inst.rotation_degrees.y = yaw_deg
	inst.scale = Vector3.ONE * scale_uni
	parent.add_child(inst)
	VoxelTownBuilderScript.apply_voxel_material_standards(inst, GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	set_gi_mode_recursive(inst, GeometryInstance3D.GI_MODE_STATIC)
	snap_node_min_y_to_zero(inst)
	inst.position.y -= sink_y
	return inst


static func make_child(node_name: String, parent: Node) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	parent.add_child(n)
	return n


static func begin_st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func commit_st(
	st: SurfaceTool,
	mesh_name: String,
	parent: Node3D,
	mat: Material,
	shadow_mode: GeometryInstance3D.ShadowCastingSetting,
	gi_mode: GeometryInstance3D.GIMode
) -> MeshInstance3D:
	var mesh := st.commit()
	if mesh == null or mesh.get_surface_count() == 0:
		return null
	var mi := MeshInstance3D.new()
	mi.name = mesh_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = shadow_mode
	mi.gi_mode = gi_mode
	parent.add_child(mi)
	return mi


static func _add_box(st: SurfaceTool, sz: Vector3, center: Vector3, yaw_deg: float, col: Color) -> void:
	_add_box_basis(st, sz, center, Basis(Vector3.UP, deg_to_rad(yaw_deg)), col)


static func _add_box_local(st: SurfaceTool, sz: Vector3, center: Vector3, yaw_deg: float, col: Color) -> void:
	_add_box_basis(st, sz, center, Basis(Vector3.UP, deg_to_rad(yaw_deg)), col)


static func _add_box_basis(st: SurfaceTool, sz: Vector3, center: Vector3, basis: Basis, col: Color) -> void:
	if record_visual_boxes:
		recorded_visual_boxes.append({
			"src": current_box_source,
			"center": current_box_offset + current_box_basis * center,
			"size": sz,
			"basis": current_box_basis * basis,
		})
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
	var xf := Transform3D(basis, pos_or_center(center))
	for q_v in QUADS:
		var q := q_v as Array
		var nrm: Vector3 = (basis * (q[4] as Vector3)).normalized()
		var v0: Vector3 = xf * ((CORNERS[int(q[0])] as Vector3) * sz)
		var v1: Vector3 = xf * ((CORNERS[int(q[1])] as Vector3) * sz)
		var v2: Vector3 = xf * ((CORNERS[int(q[2])] as Vector3) * sz)
		var v3: Vector3 = xf * ((CORNERS[int(q[3])] as Vector3) * sz)
		st.set_color(lin_col)
		st.set_normal(nrm)
		st.add_vertex(v0)
		st.add_vertex(v1)
		st.add_vertex(v2)
		st.add_vertex(v0)
		st.add_vertex(v2)
		st.add_vertex(v3)


static func pos_or_center(v: Vector3) -> Vector3:
	return v


static func add_timber_diagonal_strut(st_wood: SurfaceTool, p0: Vector3, p1: Vector3, thick: float, col: Color) -> void:
	var span := p1 - p0
	var slen := span.length()
	if slen < 0.05:
		return
	var dir := span / slen
	var up_ref := Vector3.UP if absf(dir.y) < 0.94 else Vector3.RIGHT
	var z_axis := dir.cross(up_ref).normalized()
	var y_axis := z_axis.cross(dir).normalized()
	var basis := Basis(dir, y_axis, z_axis)
	_add_box_basis(st_wood, Vector3(slen, thick, thick), (p0 + p1) * 0.5, basis, col)


static func add_frustum_24(st: SurfaceTool, center_bot: Vector3, r_bot: float, r_top: float, height_m: float, segs: int, srgb_col: Color, cap_ends: bool = false) -> void:
	var lin_col := srgb_col.srgb_to_linear()
	var slope_y := (r_bot - r_top) / maxf(0.01, height_m)
	var center_top := center_bot + Vector3(0.0, height_m, 0.0)
	for i in range(segs):
		var a0 := float(i) / float(segs) * TAU
		var a1 := float(i + 1) / float(segs) * TAU
		var am := (a0 + a1) * 0.5
		var b0 := center_bot + Vector3(cos(a0) * r_bot, 0.0, sin(a0) * r_bot)
		var b1 := center_bot + Vector3(cos(a1) * r_bot, 0.0, sin(a1) * r_bot)
		var t0 := center_bot + Vector3(cos(a0) * r_top, height_m, sin(a0) * r_top)
		var t1 := center_bot + Vector3(cos(a1) * r_top, height_m, sin(a1) * r_top)
		var nrm := Vector3(cos(am), slope_y, sin(am)).normalized()
		st.set_color(lin_col)
		st.set_normal(nrm)
		st.add_vertex(b1)
		st.add_vertex(t1)
		st.add_vertex(t0)
		st.add_vertex(b1)
		st.add_vertex(t0)
		st.add_vertex(b0)
		if cap_ends:
			st.set_color(lin_col)
			st.set_normal(Vector3.UP)
			st.add_vertex(center_top)
			st.add_vertex(t0)
			st.add_vertex(t1)
			st.set_color(lin_col)
			st.set_normal(Vector3.DOWN)
			st.add_vertex(center_bot)
			st.add_vertex(b1)
			st.add_vertex(b0)


static func add_cone_pavilion_canopy(
	st: SurfaceTool,
	eave_center: Vector3,
	radius: float,
	cone_h: float,
	num_wedges: int,
	yaw_deg: float,
	stripe_cols: Array[Color]
) -> void:
	var apex := eave_center + Vector3(0.0, cone_h, 0.0)
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	for wi in range(num_wedges):
		var a0 := float(wi) / float(num_wedges) * TAU
		var a1 := float(wi + 1) / float(num_wedges) * TAU
		var am := (a0 + a1) * 0.5
		var p0 := eave_center + b * Vector3(cos(a0) * radius, 0.0, sin(a0) * radius)
		var p1 := eave_center + b * Vector3(cos(a1) * radius, 0.0, sin(a1) * radius)
		var col: Color = stripe_cols[wi % stripe_cols.size()]
		var lin_col := col.srgb_to_linear()
		var out_xz := (b * Vector3(cos(am), 0.0, sin(am))).normalized()
		var nrm_out := Vector3(out_xz.x * cone_h, radius, out_xz.z * cone_h).normalized()

		st.set_color(lin_col)
		st.set_normal(nrm_out)
		st.add_vertex(p1)
		st.add_vertex(apex)
		st.add_vertex(p0)

		var lin_dark := col.darkened(0.22).srgb_to_linear()
		st.set_color(lin_dark)
		st.set_normal(-nrm_out)
		st.add_vertex(p0)
		st.add_vertex(apex)
		st.add_vertex(p1)

		var skirt_mid := (p0 + p1) * 0.5 - Vector3(0.0, 0.08, 0.0)
		var seg_w := (p1 - p0).length() + 0.02
		var seg_yaw := rad_to_deg(atan2(-(p1.z - p0.z), p1.x - p0.x))
		_add_box_local(st, Vector3(seg_w, 0.16, 0.06), skirt_mid, seg_yaw, col)


static func add_mist_quad(st_mist: SurfaceTool, center: Vector3, sz: Vector2, pitch_deg: float, yaw_deg: float, col: Color) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg)) * Basis(Vector3.RIGHT, deg_to_rad(pitch_deg))
	var hx := sz.x * 0.5
	var hy := sz.y * 0.5
	var p0 := center + b * Vector3(-hx, -hy, 0.0)
	var p1 := center + b * Vector3(hx, -hy, 0.0)
	var p2 := center + b * Vector3(hx, hy, 0.0)
	var p3 := center + b * Vector3(-hx, hy, 0.0)
	var n := b * Vector3.BACK
	var lcol := col.srgb_to_linear()

	st_mist.set_color(lcol)
	st_mist.set_normal(n)
	st_mist.set_uv(Vector2(0.0, 1.0))
	st_mist.add_vertex(p0)
	st_mist.set_uv(Vector2(1.0, 0.0))
	st_mist.add_vertex(p2)
	st_mist.set_uv(Vector2(1.0, 1.0))
	st_mist.add_vertex(p1)

	st_mist.set_uv(Vector2(0.0, 1.0))
	st_mist.add_vertex(p0)
	st_mist.set_uv(Vector2(0.0, 0.0))
	st_mist.add_vertex(p3)
	st_mist.set_uv(Vector2(1.0, 0.0))
	st_mist.add_vertex(p2)
