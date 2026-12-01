extends Node3D
class_name R23ExteriorStairsBuilder

## Round 22 Exterior Stairs, Approach Aprons, 2F Walkable Balconies & 2F Door Metadata Builder.
## Loads deliverables/round22/exterior_stairs_geometry.json and constructs smooth
## ConvexPolygonShape3D stair ramps, flush deck transition lips, side & balcony
## guardrails, grounded approach aprons, and 2F exterior balcony door bindings.

const H := preload("res://scripts/round23_seamless/r23_layout_helpers.gd")

const EXT_GEOM_REL := "deliverables/round22/exterior_stairs_geometry.json"
const EXT_GEOM_RES := "res://data/round22/exterior_stairs_geometry.json"

const LAYER_WALKABLE := 1
const LAYER_GUARDRAIL := 32

var _walkable_body: StaticBody3D = null
var _guardrail_body: StaticBody3D = null
var _visual_root: Node3D = null

var audit_items: Array[Dictionary] = []
var _test_specs: Array[Dictionary] = []
var _balcony_doors: Array[Dictionary] = []
var _geometry_doc: Dictionary = {}


const SKIP_SEAMLESS_BUILDINGS := {
	"plaza_house_04": true,
}

static func load_exterior_stairs_geometry() -> Dictionary:
	var rel_p := ProjectSettings.globalize_path("res://").path_join("..").path_join(EXT_GEOM_REL).simplify_path()
	if FileAccess.file_exists(rel_p):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(rel_p))
		if parsed is Dictionary:
			return parsed as Dictionary
	if FileAccess.file_exists(EXT_GEOM_RES):
		var parsed_res: Variant = JSON.parse_string(FileAccess.get_file_as_string(EXT_GEOM_RES))
		if parsed_res is Dictionary:
			return parsed_res as Dictionary
	var abs_res := ProjectSettings.globalize_path(EXT_GEOM_RES)
	if FileAccess.file_exists(abs_res):
		var parsed_abs: Variant = JSON.parse_string(FileAccess.get_file_as_string(abs_res))
		if parsed_abs is Dictionary:
			return parsed_abs as Dictionary
	return {}


func build(parent: Node3D = null, layout_spec: Dictionary = {}, support_reg: R23LayoutHelpers.SupportRegistry = null) -> void:
	name = "ExteriorStairsSystem"
	if parent != null and get_parent() != parent:
		parent.add_child(self)

	for ch in get_children():
		ch.queue_free()
	audit_items.clear()
	_test_specs.clear()
	_balcony_doors.clear()

	_geometry_doc = load_exterior_stairs_geometry()
	if _geometry_doc.is_empty():
		push_warning("[R23ExteriorStairsBuilder] Missing exterior_stairs_geometry.json")
		return

	_walkable_body = StaticBody3D.new()
	_walkable_body.name = "ExteriorStairWalkablesBody"
	_walkable_body.collision_layer = LAYER_WALKABLE
	_walkable_body.collision_mask = 0
	add_child(_walkable_body)

	_guardrail_body = StaticBody3D.new()
	_guardrail_body.name = "ExteriorStairGuardrailsBody"
	_guardrail_body.collision_layer = LAYER_GUARDRAIL
	_guardrail_body.collision_mask = 0
	add_child(_guardrail_body)

	_visual_root = Node3D.new()
	_visual_root.name = "ExteriorStairApronVisuals"
	add_child(_visual_root)

	var st_apron := H.begin_st()

	# Index runtime building transforms from layout_spec when provided
	var bpose_by_id := {}
	for b_v in (layout_spec.get("buildings", []) as Array):
		var b := b_v as Dictionary
		bpose_by_id[str(b.get("id", ""))] = b

	for inst_v in (_geometry_doc.get("instances", []) as Array):
		var inst := inst_v as Dictionary
		var bid := str(inst.get("building_id", ""))
		if SKIP_SEAMLESS_BUILDINGS.has(bid):
			continue
		if not bpose_by_id.is_empty() and not bpose_by_id.has(bid):
			continue
		var pose := (bpose_by_id.get(bid, inst.get("building_pose", {})) as Dictionary)
		var origin := Vector3(
			float(pose.get("x", 0.0)),
			float(pose.get("y", 0.0)),
			float(pose.get("z", 0.0))
		)
		var yaw_deg := float(pose.get("yaw_deg", 0.0))
		var rot_b := Basis(Vector3.UP, deg_to_rad(yaw_deg))

		var stair_ramps_out: Array[Dictionary] = []
		for rm_v in (inst.get("ramps", []) as Array):
			var rm := rm_v as Dictionary
			var p0_loc := _arr_to_v3(rm.get("p0", [0, 0, 0]) as Array)
			var p1_loc := _arr_to_v3(rm.get("p1", [0, 0, 0]) as Array)
			var p0_w := origin + rot_b * p0_loc
			var p1_w := origin + rot_b * p1_loc
			var width_m := float(rm.get("width_m", 1.0))
			var p0_lip := float(rm.get("p0_lip", 0.24))
			var p1_lip := float(rm.get("p1_lip", 0.24))
			var rid := "%s_%s" % [bid, str(rm.get("id", "ramp"))]

			# Check underlying ground elevation when building entry apron plinths
			if bool(rm.get("needs_plinth", false)):
				var sup_y := origin.y
				if support_reg != null:
					var dir_w := Vector3(p1_w.x - p0_w.x, 0.0, p1_w.z - p0_w.z).normalized()
					var probe_pt := p0_w - dir_w * 0.32
					var q := support_reg.query_top_y(probe_pt.x, probe_pt.z, p0_w.y + 0.25, false)
					if bool(q.get("hit", false)):
						sup_y = float(q.get("y", origin.y))
				p0_w.y = minf(p0_w.y, sup_y)
				_add_grounded_apron_visual(st_apron, p0_w, p1_w, width_m, sup_y - 0.28, Color(str(rm.get("plinth_color", "#9A8B76"))))

			_add_smooth_ramp_prism(_walkable_body, rid, p0_w, p1_w, width_m, p0_lip, p1_lip)

			if bool(rm.get("with_rails", false)):
				var half_off := float(rm.get("rail_half_offset", width_m * 0.5 + 0.06))
				var use_l := bool(rm.get("rail_left", true))
				var use_r := bool(rm.get("rail_right", true))
				_add_ramp_side_guardrails(_guardrail_body, rid, p0_w, p1_w, half_off, use_l, use_r)

			stair_ramps_out.append({
				"id": str(rm.get("id", "")),
				"p0": p0_w,
				"p1": p1_w,
				"width_m": width_m,
				"p0_lip": p0_lip,
				"p1_lip": p1_lip,
			})

		var pads_out: Array[Dictionary] = []
		for pd_v in (inst.get("walkable_pads", []) as Array):
			var pd := pd_v as Dictionary
			var pid := "%s_%s" % [bid, str(pd.get("id", "pad"))]
			var cx := float(pd.get("cx", 0.0))
			var py := float(pd.get("y", 0.0))
			var cz := float(pd.get("cz", 0.0))
			var sx := float(pd.get("sx", 1.0))
			var sy := float(pd.get("sy", 0.22))
			var sz := float(pd.get("sz", 1.0))
			var w_center := origin + rot_b * Vector3(cx, py - sy * 0.5, cz)
			_add_box_collider(_walkable_body, pid, w_center, Vector3(sx, sy, sz), rot_b)
			if support_reg != null:
				support_reg.add_box(pid, w_center, Vector3(sx, sy, sz), yaw_deg)
			pads_out.append({
				"id": str(pd.get("id", "")),
				"pos": w_center,
				"top_y": origin.y + py,
				"size": Vector3(sx, sy, sz),
				"yaw_deg": yaw_deg,
			})

		for gr_v in (inst.get("guardrails", []) as Array):
			var gr := gr_v as Dictionary
			var gid := "%s_%s" % [bid, str(gr.get("id", "gr"))]
			var cx := float(gr.get("cx", 0.0))
			var y0 := float(gr.get("y0", 0.0))
			var y1 := float(gr.get("y1", 1.5))
			var cz := float(gr.get("cz", 0.0))
			var sx := float(gr.get("sx", 0.2))
			var sz := float(gr.get("sz", 0.2))
			var sy := maxf(0.25, y1 - y0)
			var w_center := origin + rot_b * Vector3(cx, (y0 + y1) * 0.5, cz)
			_add_box_collider(_guardrail_body, gid, w_center, Vector3(sx, sy, sz), rot_b)

		var doors_world: Array[Dictionary] = []
		for dr_v in (inst.get("doors_2f", []) as Array):
			var dr := dr_v as Dictionary
			var d_loc := _arr_to_v3(dr.get("local", [0, 0, 0]) as Array)
			var w_loc := _arr_to_v3(dr.get("wall_local", [0, 0, 0]) as Array)
			doors_world.append({
				"id": str(dr.get("id", "")),
				"building_id": bid,
				"label_zh": str(dr.get("label_zh", "2F 阳台门")),
				"pos_world": origin + rot_b * d_loc,
				"wall_pos_world": origin + rot_b * w_loc,
				"yaw_deg": yaw_deg,
			})

		if inst.has("active_balcony_door"):
			var ad := inst["active_balcony_door"] as Dictionary
			var primary_loc := Vector3(-1.82, 2.96, 2.42)
			if not doors_world.is_empty():
				var dr0 := (inst["doors_2f"] as Array)[0] as Dictionary
				primary_loc = _arr_to_v3(dr0.get("local", [-1.82, 2.96, 2.42]) as Array)
			var act_world := origin + rot_b * primary_loc
			_balcony_doors.append({
				"id": str(ad.get("id", "door_guild_2f")),
				"building_id": bid,
				"interior_id": str(ad.get("interior_id", "adventurer_guild_hq")),
				"floor": str(ad.get("floor", "2F")),
				"label_zh": str(ad.get("label_zh", "冒险者行会 2F 阳台门")),
				"interact_world": act_world,
				"entry_spawn_offset_from_interior_origin": _arr_to_v3(ad.get("entry_spawn_offset_from_interior_origin", [6.2, 3.6, -1.8]) as Array),
				"exit_world": act_world,
				"exit_yaw_deg": yaw_deg,
			})

		var main_p0 := stair_ramps_out[0]["p0"] as Vector3 if not stair_ramps_out.is_empty() else origin
		var main_p1 := stair_ramps_out[-1]["p1"] as Vector3 if not stair_ramps_out.is_empty() else origin
		# Pick the main ascending stair flight as canonical p0 -> p1 when multiple ramp pieces exist
		for sr_item in stair_ramps_out:
			var r_id := str(sr_item["id"])
			if r_id == "right_main_stair" or r_id == "left_exterior_stair" or r_id == "chapel_front_plinth":
				main_p0 = sr_item["p0"] as Vector3
				main_p1 = sr_item["p1"] as Vector3
				break

		_test_specs.append({
			"stair_id": str(inst.get("stair_id", bid)),
			"secondary_stair_id": str(inst.get("secondary_stair_id", "")),
			"building_id": bid,
			"asset_id": str(inst.get("asset_id", "")),
			"tier": str(inst.get("tier", "+24m")),
			"target_desc": str(inst.get("target_desc", "")),
			"p0": main_p0,
			"p1": main_p1,
			"ramps": stair_ramps_out,
			"balcony_pads": pads_out,
			"doors_2f": doors_world,
		})

		var mid_pos := (main_p0 + main_p1) * 0.5
		var span_v := main_p1 - main_p0
		audit_items.append({
			"id": str(inst.get("stair_id", bid)),
			"category": "exterior_stair",
			"tier": str(inst.get("tier", "+24m")),
			"pos": mid_pos,
			"size": Vector3(maxf(1.0, absf(span_v.x)), maxf(0.5, absf(span_v.y)), maxf(1.0, absf(span_v.z))),
			"yaw": yaw_deg,
			"sample_mode": "center",
			"allow_water": false,
			"p0": main_p0,
			"p1": main_p1,
		})
		for pd_out in pads_out:
			var pd_pos := pd_out["pos"] as Vector3
			var pd_sz := pd_out["size"] as Vector3
			var pd_top := Vector3(pd_pos.x, float(pd_out.get("top_y", pd_pos.y)), pd_pos.z)
			audit_items.append({
				"id": "%s_%s" % [bid, str(pd_out["id"])],
				"category": "exterior_stair",
				"tier": str(inst.get("tier", "+24m")),
				"pos": pd_top,
				"size": pd_sz,
				"yaw": yaw_deg,
				"sample_mode": "center",
				"allow_water": false,
				"p0": main_p0,
				"p1": main_p1,
			})

	H.commit_st(st_apron, "ExteriorStairApproachAprons", _visual_root, H.create_masonry_material(), GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)


func set_world_visible(vis: bool) -> void:
	if _visual_root != null and is_instance_valid(_visual_root):
		_visual_root.visible = vis


func get_exterior_stair_test_specs() -> Array[Dictionary]:
	return _test_specs.duplicate(true)


func get_exterior_balcony_doors() -> Array[Dictionary]:
	return _balcony_doors.duplicate(true)


func get_walkable_body() -> StaticBody3D:
	return _walkable_body


func get_guardrail_body() -> StaticBody3D:
	return _guardrail_body


static func _arr_to_v3(a: Array) -> Vector3:
	if a.size() < 3:
		return Vector3.ZERO
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


func _add_smooth_ramp_prism(body: StaticBody3D, rid: String, p0: Vector3, p1: Vector3, width_m: float, p0_lip: float, p1_lip: float) -> void:
	var dir_xz := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z)
	var horiz_len := dir_xz.length()
	if horiz_len < 0.05:
		return
	var fwd := dir_xz / horiz_len
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	var hw := width_m * 0.5
	var soffit_depth := 0.38

	# Main exact 8-vertex convex prism strictly from p0 -> p1 (zero concave lip wrap!)
	var pts := PackedVector3Array([
		p0 - right * hw,
		p0 + right * hw,
		p0 - right * hw + Vector3(0.0, -soffit_depth, 0.0),
		p0 + right * hw + Vector3(0.0, -soffit_depth, 0.0),
		p1 - right * hw,
		p1 + right * hw,
		p1 - right * hw + Vector3(0.0, -soffit_depth, 0.0),
		p1 + right * hw + Vector3(0.0, -soffit_depth, 0.0),
	])
	var shp := ConvexPolygonShape3D.new()
	shp.points = pts
	var cs := CollisionShape3D.new()
	cs.name = "%s_Prism" % rid
	cs.shape = shp
	body.add_child(cs)

	# Flush horizontal entry/exit transition lips (BoxShape3D top strictly == p0.y / p1.y)
	var lip_h := 0.36
	var yaw := rad_to_deg(atan2(-fwd.z, fwd.x))
	var b_flat := Basis(Vector3.UP, deg_to_rad(yaw))
	if p0_lip > 0.01:
		var lip0_c := p0 - fwd * (p0_lip * 0.5) + Vector3(0.0, -lip_h * 0.5, 0.0)
		_add_box_collider(body, "%s_LipP0" % rid, lip0_c, Vector3(p0_lip + 0.04, lip_h, width_m), b_flat)
	if p1_lip > 0.01:
		var lip1_c := p1 + fwd * (p1_lip * 0.5) + Vector3(0.0, -lip_h * 0.5, 0.0)
		_add_box_collider(body, "%s_LipP1" % rid, lip1_c, Vector3(p1_lip + 0.04, lip_h, width_m), b_flat)


func _add_ramp_side_guardrails(body: StaticBody3D, rid: String, p0: Vector3, p1: Vector3, half_off: float, use_l: bool, use_r: bool) -> void:
	var dir_xz := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z)
	var horiz_len := dir_xz.length()
	if horiz_len < 0.05:
		return
	var fwd := dir_xz / horiz_len
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	var dy := p1.y - p0.y
	var yaw := rad_to_deg(atan2(-fwd.z, fwd.x))
	var slope := atan2(dy, horiz_len)
	var raw_len := maxf(0.20, sqrt(horiz_len * horiz_len + dy * dy) - 0.04)
	var ramp_basis := Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.FORWARD, -slope)

	var sides: Array[Array] = []
	if use_l:
		sides.append(["L", -1.0])
	if use_r:
		sides.append(["R", 1.0])
	for item in sides:
		var tag := str(item[0])
		var sgn := float(item[1])
		var rp0 := p0 + right * (half_off * sgn)
		var rp1 := p1 + right * (half_off * sgn)
		var rmid := (rp0 + rp1) * 0.5 - fwd * 0.04
		_add_box_collider(body, "%s_Rail_%s" % [rid, tag], rmid + Vector3(0.0, 0.95, 0.0), Vector3(raw_len, 2.0, 0.16), ramp_basis)
		# Flared entry cap at p0 mouth
		var cap := CollisionShape3D.new()
		cap.name = "%s_Cap0_%s" % [rid, tag]
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.11
		cyl.height = 1.9
		cap.shape = cyl
		cap.position = rp0 - fwd * 0.04 + Vector3(0.0, 0.90, 0.0)
		body.add_child(cap)


func _add_box_collider(body: StaticBody3D, cname: String, pos: Vector3, size: Vector3, rot_b: Basis) -> void:
	var cs := CollisionShape3D.new()
	cs.name = cname
	var bx := BoxShape3D.new()
	bx.size = size
	cs.shape = bx
	cs.transform = Transform3D(rot_b, pos)
	body.add_child(cs)


func _add_grounded_apron_visual(st: SurfaceTool, p0: Vector3, p1: Vector3, width_m: float, bot_y: float, col: Color) -> void:
	var dir_xz := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z)
	var horiz_len := dir_xz.length()
	if horiz_len < 0.05 or p1.y <= p0.y + 0.01:
		return
	var fwd := dir_xz / horiz_len
	var yaw := rad_to_deg(atan2(-fwd.z, fwd.x))
	var b_flat := Basis(Vector3.UP, deg_to_rad(yaw))
	var n_treads := 3
	for i in range(n_treads):
		var t0 := float(i) / float(n_treads)
		var t1 := float(i + 1) / float(n_treads)
		var xz := p0.lerp(p1, 0.5 * (t0 + t1))
		var top_y := lerpf(p0.y, p1.y, t1)
		var h_box := maxf(0.18, top_y - bot_y)
		var run_len := maxf(0.08, horiz_len / float(n_treads))
		H._add_box_basis(st, Vector3(run_len, h_box, width_m), Vector3(xz.x, top_y - h_box * 0.5, xz.z), b_flat, col)
