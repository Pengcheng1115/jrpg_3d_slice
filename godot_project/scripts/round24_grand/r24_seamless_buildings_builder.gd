extends Node3D
class_name R24SeamlessBuildingsBuilder

## Round 23 Seamless Multi-Part Hollow Buildings Builder
## Instantiates b_house_02_r23 (Morningwind Tavern) & b_house_04_r23 (East 2F-Balcony House)
## in shared town world coordinates with:
##   - Disjoint multi-part voxel GLBs (scale = Vector3.ONE always)
##   - Walkable floor slabs, smooth interior/exterior stair prisms, balcony pads & guardrails
##   - Per-building CameraBlockerBody (LAYER_CAMERA_WALL, dynamically disabled inside/near doors)
##   - Auto-opening double-leaf hinged doors via Area3D + party proximity (zero snagging)
##   - Per-floor Area3D zones with [2.00m, 2.50m] stairwell overlap + vertical floor hysteresis
##   - Instant wall/roof cutaway visibility with [0.14, 0.28] camera-dot hysteresis
##   - Shared-world Route B tavern_vox furniture, warm OmniLight3D lighting, indoor NPCs & inn rest

const H := preload("res://scripts/round24_grand/r24_layout_helpers.gd")
const VoxelTownBuilderScript := preload("res://scripts/voxel_r11/voxel_town_builder.gd")
const VoxelProceduralRigScript := preload("res://scripts/voxel_r11/voxel_procedural_rig.gd")

const SPEC_RES_PATH := "res://data/round24/hollow_geometry_spec_r24.json"
const SPEC_REL_PATH := "deliverables/round24/hollow_geometry_spec_r24.json"
const VILLAGER_CHIBI_DIR := "res://assets/round20_stage25/villagers_chibi"

const TAVERN_PROP_FILES := {
	"r22_tav_bar_counter": "res://assets/round22_polish/tavern_vox/r22_tav_bar_counter_vox.glb",
	"r22_tav_barrel_rack": "res://assets/round22_polish/tavern_vox/r22_tav_barrel_rack_vox.glb",
	"r22_tav_banquet_table": "res://assets/round22_polish/tavern_vox/r22_tav_banquet_table_vox.glb",
	"r22_tav_fireplace": "res://assets/round22_polish/tavern_vox/r22_tav_fireplace_vox.glb",
	"r22_tav_bottle_shelf": "res://assets/round22_polish/tavern_vox/r22_tav_bottle_shelf_vox.glb",
	"r22_tav_guest_bed": "res://assets/round22_polish/tavern_vox/r22_tav_guest_bed_vox.glb",
	"r22_tav_nightstand_desk": "res://assets/round22_polish/tavern_vox/r22_tav_nightstand_desk_vox.glb",
	"r22_tav_wardrobe_chest": "res://assets/round22_polish/tavern_vox/r22_tav_wardrobe_chest_vox.glb",
}

const LAYER_WALKABLE := 1
const LAYER_SOLID := 2
const LAYER_NPC := 4
const LAYER_PLAYER := 8
const LAYER_COMPANION := 16
const LAYER_GUARDRAIL := 32
const LAYER_CAMERA_WALL := 128

const ZONE_OVERLAP_Y_MIN := 1.98
const ZONE_OVERLAP_Y_MAX := 2.52
const FLOOR_SWITCH_UP_Y := 2.15
const FLOOR_SWITCH_DOWN_Y := 1.75
const CUTAWAY_HIDE_DOT := 0.28
const CUTAWAY_SHOW_DOT := 0.14

const DOOR_OPEN_SEC := 0.25
const DOOR_HOLD_SEC := 0.65
const DOOR_CLOSE_SEC := 0.35

const REC_CAM_DIST := 4.6
const REC_CAM_PITCH := -44.0
const REC_CAM_FOV := 44.0

const COL_WALNUT := Color("#4A2E1B")
const COL_WALNUT_DARK := Color("#362012")
const COL_OAK_DARK := Color("#4A2C18")
const COL_OAK_MID := Color("#9C6B3B")
const COL_OAK_WARM := Color("#B5804B")
const COL_RUG_RED := Color("#8B1E1E")
const COL_RUG_GOLD := Color("#D4A84F")
const COL_RUG_BLUE := Color("#2F4E73")
const COL_RUG_SAGE := Color("#3A6B52")
const COL_BRASS := Color("#D8A642")
const COL_IRON := Color("#2E3238")

var audit_items: Array[Dictionary] = []
var building_records: Array[Dictionary] = []
var asset_load_status: Dictionary = {}

var _hollow_spec: Dictionary = {}
var _buildings: Array[Dictionary] = []
var _interactables: Array[Dictionary] = []
var _indoor_npcs: Array[Dictionary] = []
var _support_reg: H.SupportRegistry = null
var _world_root: Node3D = null

var _proc_mat: Material = null
var _ember_mat: StandardMaterial3D = null
var _brass_mat: StandardMaterial3D = null
var _glass_mat: StandardMaterial3D = null

var _active_building_id: String = ""
var _active_floor_idx: int = -1
var _last_cam_blocker_rid: RID = RID()
var _last_state: Dictionary = {
	"in_seamless_interior": false,
	"building_id": "",
	"room_title": "",
	"floor_idx": -1,
	"recommended_cam_dist": REC_CAM_DIST,
	"recommended_cam_pitch": REC_CAM_PITCH,
	"recommended_cam_fov": REC_CAM_FOV,
	"active_cam_blocker_rid": RID(),
}


static func load_hollow_geometry_spec() -> Dictionary:
	if FileAccess.file_exists(SPEC_RES_PATH):
		var p_res: Variant = JSON.parse_string(FileAccess.get_file_as_string(SPEC_RES_PATH))
		if p_res is Dictionary:
			return p_res as Dictionary
	var abs_res := ProjectSettings.globalize_path(SPEC_RES_PATH)
	if FileAccess.file_exists(abs_res):
		var p_abs: Variant = JSON.parse_string(FileAccess.get_file_as_string(abs_res))
		if p_abs is Dictionary:
			return p_abs as Dictionary
	var rel_p := ProjectSettings.globalize_path("res://").path_join("..").path_join(SPEC_REL_PATH).simplify_path()
	if FileAccess.file_exists(rel_p):
		var p_rel: Variant = JSON.parse_string(FileAccess.get_file_as_string(rel_p))
		if p_rel is Dictionary:
			return p_rel as Dictionary
	return {}


func clear() -> void:
	audit_items.clear()
	building_records.clear()
	asset_load_status.clear()
	_buildings.clear()
	_interactables.clear()
	_indoor_npcs.clear()
	_active_building_id = ""
	_active_floor_idx = -1
	_last_cam_blocker_rid = RID()
	_last_state = {
		"in_seamless_interior": false,
		"building_id": "",
		"room_title": "",
		"floor_idx": -1,
		"recommended_cam_dist": REC_CAM_DIST,
		"recommended_cam_pitch": REC_CAM_PITCH,
		"recommended_cam_fov": REC_CAM_FOV,
		"active_cam_blocker_rid": RID(),
	}
	if _world_root != null and is_instance_valid(_world_root):
		_world_root.queue_free()
	_world_root = null
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()


func build(
	parent: Node3D = null,
	_layout_spec: Dictionary = {},
	support_reg: H.SupportRegistry = null,
	_lighting_rig: Node = null
) -> void:
	clear()
	name = "R23SeamlessBuildingsSystem"
	if parent != null and get_parent() != parent:
		parent.add_child(self)
	_support_reg = support_reg

	_init_materials()
	_hollow_spec = load_hollow_geometry_spec()
	if _hollow_spec.is_empty():
		push_error("[R24SeamlessBuildingsBuilder] Failed to load hollow_geometry_spec.json")
		return

	_world_root = Node3D.new()
	_world_root.name = "SeamlessBuildingsWorldRoot"
	add_child(_world_root)

	var prev_record_boxes := H.record_visual_boxes
	H.record_visual_boxes = false
	var bmap := _hollow_spec.get("buildings", {}) as Dictionary
	for bkey in ["b_grand_tavern_r24", "b_house_04_r23"]:
		if not bmap.has(bkey):
			push_warning("[R24SeamlessBuildingsBuilder] Missing spec key: %s" % bkey)
			continue
		var bspec := bmap[bkey] as Dictionary
		_build_single_hollow_building(bkey, bspec)
	H.record_visual_boxes = prev_record_boxes


func set_world_visible(vis: bool) -> void:
	visible = vis
	if _world_root != null and is_instance_valid(_world_root):
		_world_root.visible = vis


func get_seamless_interactables() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item in _interactables:
		out.append(item.duplicate(true))
	return out


func get_indoor_npcs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for npc in _indoor_npcs:
		out.append(npc.duplicate(true))
	return out


func get_building_states() -> Dictionary:
	var out := {}
	for b in _buildings:
		var cb := b["cam_blocker_body"] as StaticBody3D
		out[str(b["building_id"])] = {
			"asset_id": str(b["asset_id"]),
			"floor_idx": int(b["floor_idx"]),
			"cam_blocker_layer": cb.collision_layer if cb != null else -1,
			"roof_visible": _is_part_visible(b, "roof"),
			"floor_2f_visible": _is_part_visible(b, "floor_2f_slab"),
		}
	return out


func get_door_states() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for b in _buildings:
		for d in (b.get("doors", []) as Array):
			var dd := d as Dictionary
			var col_body := dd.get("closed_blocker_body", null) as StaticBody3D
			out.append({
				"building_id": str(b["building_id"]),
				"door_id": str(dd["id"]),
				"floor_idx": int(dd["floor_idx"]),
				"open_ratio": float(dd["open_ratio"]),
				"hold_timer": float(dd["hold_timer"]),
				"blocker_layer": col_body.collision_layer if col_body != null else 0,
				"visible": (dd["door_root"] as Node3D).visible,
			})
	return out


func get_building_spec(bid: String) -> Dictionary:
	for b in _buildings:
		if str(b["building_id"]) == bid or str(b["asset_id"]) == bid:
			return (b["spec"] as Dictionary).duplicate(true)
	return {}


func update_seamless_buildings(
	dt: float,
	player_body: Node3D,
	companions: Array = [],
	player_cam: Camera3D = null
) -> Dictionary:
	var step_dt := clampf(dt, 0.0, 0.1)
	var party_bodies: Array[Node3D] = []
	if player_body != null and is_instance_valid(player_body):
		party_bodies.append(player_body)
	for c_v in companions:
		if c_v is Dictionary:
			var cb := (c_v as Dictionary).get("body", null) as Node3D
			if cb != null and is_instance_valid(cb) and cb.visible:
				party_bodies.append(cb)

	var next_building_id := ""
	var next_floor_idx := -1
	var next_room_title := ""
	var next_cam_dist := REC_CAM_DIST
	var next_cam_pitch := REC_CAM_PITCH
	var next_cam_fov := REC_CAM_FOV
	var next_cam_blocker_rid := _last_cam_blocker_rid

	for b in _buildings:
		var root := b["root"] as Node3D
		var bid := str(b["building_id"])
		var prev_floor := int(b["floor_idx"])
		var inside_floor := _detect_player_floor_in_building(b, player_body, prev_floor)
		b["floor_idx"] = inside_floor

		if inside_floor >= 0 and next_building_id.is_empty():
			next_building_id = bid
			next_floor_idx = inside_floor
			var bspec := b["spec"] as Dictionary
			var titles := bspec.get("room_titles", {}) as Dictionary
			next_room_title = str(titles.get("floor_2f" if inside_floor == 1 else "floor_1f", bid))
			next_cam_dist = float(bspec.get("recommended_cam_dist", REC_CAM_DIST))
			next_cam_pitch = float(bspec.get("recommended_cam_pitch", REC_CAM_PITCH))
			next_cam_fov = float(bspec.get("recommended_cam_fov", REC_CAM_FOV))
			var cb_body := b["cam_blocker_body"] as StaticBody3D
			if cb_body != null:
				next_cam_blocker_rid = cb_body.get_rid()
				_last_cam_blocker_rid = next_cam_blocker_rid

		_step_building_doors(b, step_dt, party_bodies)
		_update_building_cam_blocker(b, player_body, inside_floor >= 0)
		_apply_building_visibility(b, player_cam)

	# Keep indoor NPC idle animations gently breathing with varied conversational head/body sway
	var t_sec := float(Time.get_ticks_msec()) * 0.001
	for ni in range(_indoor_npcs.size()):
		var npc := _indoor_npcs[ni]
		var nroot := npc.get("node", null) as Node3D
		var rig := npc.get("rig", null) as VoxelProceduralRig
		if nroot != null and is_instance_valid(nroot) and nroot.is_visible_in_tree() and rig != null:
			var sway_deg := sin(t_sec * 1.15 + float(ni) * 1.73) * 5.5
			rig.set_motion_state("idle", Vector3.ZERO, true)
			rig.update_rig(step_dt, nroot.global_position, float(npc.get("facing_deg", 0.0)) + sway_deg, Vector3.ZERO, true)

	_active_building_id = next_building_id
	_active_floor_idx = next_floor_idx

	var in_seamless := (not next_building_id.is_empty() and next_floor_idx >= 0)
	_last_state = {
		"in_seamless_interior": in_seamless,
		"building_id": next_building_id,
		"room_title": next_room_title,
		"floor_idx": next_floor_idx,
		"recommended_cam_dist": next_cam_dist,
		"recommended_cam_pitch": next_cam_pitch,
		"recommended_cam_fov": next_cam_fov,
		"active_cam_blocker_rid": next_cam_blocker_rid if (in_seamless or _last_cam_blocker_rid.is_valid()) else RID(),
	}
	return _last_state


func update_cutaway_for_camera(player_cam: Camera3D) -> void:
	for b in _buildings:
		_apply_building_visibility(b, player_cam)


# ---------------------------------------------------------------------------
# Building Construction
# ---------------------------------------------------------------------------
func _build_single_hollow_building(asset_id: String, bspec: Dictionary) -> void:
	var bid := str(bspec.get("building_id", asset_id))
	var pose := bspec.get("world_pose", {}) as Dictionary
	var wpos := Vector3(float(pose.get("x", 0.0)), float(pose.get("y", 0.0)), float(pose.get("z", 0.0)))
	var yaw_deg := float(pose.get("yaw_deg", 0.0))
	var rot_b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var outer_sz_arr := bspec.get("outer_size_m", [8.0, 8.0, 7.0]) as Array
	var outer_sz := Vector3(float(outer_sz_arr[0]), float(outer_sz_arr[1]), float(outer_sz_arr[2]))

	var root := Node3D.new()
	root.name = "SeamlessBld_%s_%s" % [bid, asset_id]
	root.position = wpos
	root.rotation_degrees.y = yaw_deg
	root.scale = Vector3.ONE
	_world_root.add_child(root)

	# 1. Load all disjoint multi-part GLBs strictly at local (0,0,0), scale = Vector3.ONE
	var parts_map := bspec.get("parts", {}) as Dictionary
	var part_nodes: Dictionary = {}
	var all_loaded := true
	for pkey_v in parts_map.keys():
		var pkey := str(pkey_v)
		var pinfo := parts_map[pkey] as Dictionary
		var glb_path := str(pinfo.get("glb_path", ""))
		var inst := H.load_glb_node(glb_path)
		if inst == null:
			all_loaded = false
			push_warning("[R24SeamlessBuildingsBuilder] Missing hollow part GLB: %s" % glb_path)
			asset_load_status["%s_%s" % [asset_id, pkey]] = {"path": glb_path, "loaded": false, "scale": [1.0, 1.0, 1.0]}
			continue
		inst.name = "Part_%s" % pkey
		inst.position = Vector3.ZERO
		inst.rotation = Vector3.ZERO
		inst.scale = Vector3.ONE
		root.add_child(inst)
		H.prepare_route_b_instance(inst)
		H.set_gi_mode_recursive(inst, GeometryInstance3D.GI_MODE_STATIC)
		part_nodes[pkey] = inst
		asset_load_status["%s_%s" % [asset_id, pkey]] = {"path": glb_path, "loaded": true, "scale": [1.0, 1.0, 1.0]}

	# 2. Physics Bodies (Walkable, Solid, Guardrails, Dedicated CameraBlocker)
	var walk_body := StaticBody3D.new()
	walk_body.name = "SeamlessWalkableBody"
	walk_body.collision_layer = LAYER_WALKABLE | LAYER_CAMERA_WALL
	walk_body.collision_mask = 0
	root.add_child(walk_body)

	var solid_body := StaticBody3D.new()
	solid_body.name = "SeamlessSolidBody"
	solid_body.collision_layer = LAYER_SOLID
	solid_body.collision_mask = 0
	root.add_child(solid_body)

	var rail_body := StaticBody3D.new()
	rail_body.name = "SeamlessGuardrailBody"
	rail_body.collision_layer = LAYER_GUARDRAIL
	rail_body.collision_mask = 0
	root.add_child(rail_body)

	var cam_blocker_body := StaticBody3D.new()
	cam_blocker_body.name = "SeamlessCamBlockerBody"
	cam_blocker_body.collision_layer = LAYER_CAMERA_WALL
	cam_blocker_body.collision_mask = 0
	root.add_child(cam_blocker_body)

	# 2a. Floor slabs (1F + 2F split around stairwell) + SupportRegistry
	for fc_v in (bspec.get("floor_colliders_local", []) as Array):
		var fc := fc_v as Dictionary
		var fid := "%s_%s" % [bid, str(fc.get("id", "floor"))]
		var lc := _arr_to_v3(fc.get("center", [0, 0, 0]) as Array)
		var lsz := _arr_to_v3(fc.get("size", [1, 0.2, 1]) as Array)
		_add_local_box_collider(walk_body, fid, lc, lsz)
		if _support_reg != null:
			_support_reg.add_box(fid, wpos + rot_b * lc, lsz, yaw_deg)

	# 2b. Balcony pads + SupportRegistry + audit_items
	for bp_v in (bspec.get("balcony_pads_local", []) as Array):
		var bp := bp_v as Dictionary
		var bpid := "%s_%s" % [bid, str(bp.get("id", "balc"))]
		var lc := _arr_to_v3(bp.get("center", [0, 0, 0]) as Array)
		var lsz := _arr_to_v3(bp.get("size", [1, 0.2, 1]) as Array)
		_add_local_box_collider(walk_body, bpid, lc, lsz)
		if _support_reg != null:
			_support_reg.add_box(bpid, wpos + rot_b * lc, lsz, yaw_deg)
		var top_local := Vector3(lc.x, lc.y + lsz.y * 0.5, lc.z)
		audit_items.append({
			"id": bpid,
			"category": "balcony_pad",
			"tier": "+24m",
			"pos": wpos + rot_b * top_local,
			"size": lsz,
			"yaw": yaw_deg,
			"sample_mode": "center",
			"allow_water": false,
		})

	# 2c. Smooth Interior Staircase Ramp + Lips + Stairwell & Mid-Flight Guardrails
	var istair := bspec.get("interior_stair", {}) as Dictionary
	if not istair.is_empty():
		var p0 := _arr_to_v3(istair.get("p0_local", [0, 0, 0]) as Array)
		var p1 := _arr_to_v3(istair.get("p1_local", [0, 3, 0]) as Array)
		var st_w := float(istair.get("width_m", 1.2))
		var p0_lip := float(istair.get("p0_lip", 0.16))
		var p1_lip := float(istair.get("p1_lip", 0.16))
		_add_smooth_ramp_prism(walk_body, "%s_IntStair" % bid, p0, p1, st_w, p0_lip, p1_lip)
		for gr_v in (istair.get("guardrails_local", []) as Array):
			var gr := gr_v as Dictionary
			_add_local_box_collider(rail_body, "%s_%s" % [bid, str(gr.get("id", "gr"))], _arr_to_v3(gr["center"] as Array), _arr_to_v3(gr["size"] as Array))
		# Add slim sloped mid-flight handrail collider(s) on open edge(s) so party never steps sideways off mid-stair
		var open_sides := istair.get("open_rail_sides", [-1.0]) as Array
		for si in range(open_sides.size()):
			var side_sgn := float(open_sides[si])
			_add_sloped_stair_rail(rail_body, "%s_IntStairMidRail_%d" % [bid, si], p0, p1, st_w * 0.5 + 0.06, side_sgn)

	# 2d. Exterior Ramps (front doorstep + b_house_04_r23 exterior stair & corner turns)
	for er_v in (bspec.get("exterior_ramps_local", []) as Array):
		var er := er_v as Dictionary
		var erid := "%s_%s" % [bid, str(er.get("id", "ext_ramp"))]
		var p0 := _arr_to_v3(er.get("p0", [0, 0, 0]) as Array)
		var p1 := _arr_to_v3(er.get("p1", [0, 0, 0]) as Array)
		var rw := float(er.get("width_m", 1.0))
		var lip0 := float(er.get("p0_lip", 0.14))
		var lip1 := float(er.get("p1_lip", 0.14))
		_add_smooth_ramp_prism(walk_body, erid, p0, p1, rw, lip0, lip1)
		audit_items.append({
			"id": erid + "_p0",
			"category": "exterior_ramp_end",
			"tier": "+24m",
			"pos": wpos + rot_b * p0,
			"size": Vector3(rw, 0.2, 0.3),
			"yaw": yaw_deg,
			"sample_mode": "center",
			"allow_water": false,
		})
		audit_items.append({
			"id": erid + "_p1",
			"category": "exterior_ramp_end",
			"tier": "+24m",
			"pos": wpos + rot_b * p1,
			"size": Vector3(rw, 0.2, 0.3),
			"yaw": yaw_deg,
			"sample_mode": "center",
			"allow_water": false,
		})

	# 2e. Balcony & Exterior Stair Guardrails
	for bgr_v in (bspec.get("balcony_guardrails_local", []) as Array):
		var bgr := bgr_v as Dictionary
		_add_local_box_collider(rail_body, "%s_%s" % [bid, str(bgr.get("id", "balc_gr"))], _arr_to_v3(bgr["center"] as Array), _arr_to_v3(bgr["size"] as Array))

	# 2f. Wall Colliders (already split around doorways)
	for wc_v in (bspec.get("wall_colliders_local", []) as Array):
		var wc := wc_v as Dictionary
		_add_local_box_collider(solid_body, "%s_%s" % [bid, str(wc.get("id", "wall"))], _arr_to_v3(wc["center"] as Array), _arr_to_v3(wc["size"] as Array))

	# 2g. Per-Building Camera Blocker Boxes (separate StaticBody3D)
	for cb_v in (bspec.get("camera_blocker_boxes_local", []) as Array):
		var cb := cb_v as Dictionary
		_add_local_box_collider(cam_blocker_body, "%s_%s" % [bid, str(cb.get("id", "cam_blk"))], _arr_to_v3(cb["center"] as Array), _arr_to_v3(cb["size"] as Array))

	# 3. Per-Floor Area3D Zones with [1.98m, 2.52m] Stairwell Overlap
	var inner_b := bspec.get("inner_bounds_local", {}) as Dictionary
	var ix0 := float(inner_b.get("x0", -3.0))
	var ix1 := float(inner_b.get("x1", 3.0))
	var iz0 := float(inner_b.get("z0", -2.5))
	var iz1 := float(inner_b.get("z1", 2.5))
	var inner_cx := (ix0 + ix1) * 0.5
	var inner_cz := (iz0 + iz1) * 0.5
	var inner_sx := ix1 - ix0
	var inner_sz := iz1 - iz0
	var eave_y := float(bspec.get("eave_y_local", 5.68))
	var f2_y := float(bspec.get("floor_2f_y_local", 2.92))
	var ov_y_min := ZONE_OVERLAP_Y_MIN if f2_y < 3.2 else 2.50
	var ov_y_max := ZONE_OVERLAP_Y_MAX if f2_y < 3.2 else 3.25
	var sw_up_y := FLOOR_SWITCH_UP_Y if f2_y < 3.2 else (f2_y - 0.58)
	var sw_down_y := FLOOR_SWITCH_DOWN_Y if f2_y < 3.2 else (f2_y - 1.08)
	var fr_mid_y := 1.95 if f2_y < 3.2 else (f2_y - 1.00)

	var zone_1f := _create_floor_zone(root, "Zone_1F", Vector3(inner_cx, (0.04 + ov_y_max) * 0.5, inner_cz), Vector3(inner_sx, ov_y_max - 0.04, inner_sz))
	var zone_2f := _create_floor_zone(root, "Zone_2F", Vector3(inner_cx, (ov_y_min + eave_y + 0.15) * 0.5, inner_cz), Vector3(inner_sx, eave_y + 0.15 - ov_y_min, inner_sz))

	# 4. Auto-Opening Double-Leaf Hinged Doors
	var doors_list: Array[Dictionary] = []
	for d_v in (bspec.get("doors", []) as Array):
		var dspec := d_v as Dictionary
		doors_list.append(_build_auto_door(root, bid, dspec))

	# 5. Interior Furniture, Warm Lighting, Wall Decor & Indoor NPCs
	var floor_1f_group := Node3D.new()
	floor_1f_group.name = "Interior_1F_Group"
	root.add_child(floor_1f_group)

	var floor_2f_group := Node3D.new()
	floor_2f_group.name = "Interior_2F_Group"
	root.add_child(floor_2f_group)

	var lights_1f := Node3D.new()
	lights_1f.name = "Lights_1F"
	root.add_child(lights_1f)

	var lights_2f := Node3D.new()
	lights_2f.name = "Lights_2F"
	root.add_child(lights_2f)

	if asset_id == "b_grand_tavern_r24":
		_populate_grand_tavern_interior(root, wpos, yaw_deg, rot_b, floor_1f_group, floor_2f_group, lights_1f, lights_2f, solid_body, part_nodes)
	elif asset_id == "b_house_02_r23":
		_populate_tavern_interior(root, wpos, yaw_deg, rot_b, floor_1f_group, floor_2f_group, lights_1f, lights_2f, solid_body, part_nodes)
	else:
		_populate_house04_interior(root, wpos, yaw_deg, rot_b, floor_1f_group, floor_2f_group, lights_1f, lights_2f, solid_body, part_nodes)

	# 6. Register Building Record & Audit Items
	building_records.append({
		"id": bid,
		"asset_id": asset_id,
		"tier": "+24m",
		"glb_path": str((parts_map.get("floor_1f_base", {}) as Dictionary).get("glb_path", "")),
		"loaded": all_loaded,
		"pos": wpos,
		"yaw_deg": yaw_deg,
		"w": outer_sz.x,
		"h": outer_sz.y,
		"d": outer_sz.z,
		"measured_size": [outer_sz.x, outer_sz.y, outer_sz.z],
		"scale": [1.0, 1.0, 1.0],
		"foundation_mode": "flush",
		"generated_foundation": "flush_sill",
		"foundation_bot_y": wpos.y,
		"node": root,
	})
	audit_items.append({
		"id": "bld_" + bid,
		"category": "building",
		"tier": "+24m",
		"pos": wpos,
		"size": outer_sz,
		"yaw": yaw_deg,
		"sample_mode": "corners_and_center",
		"allow_water": false,
		"generated_foundation": "flush_sill",
		"foundation_bot_y": wpos.y,
		"is_gatehouse": false,
	})

	var wall_vis_state := {
		"wall_1f_north": true, "wall_1f_south": true, "wall_1f_west": true, "wall_1f_east": true,
		"wall_2f_north": true, "wall_2f_south": true, "wall_2f_west": true, "wall_2f_east": true,
	}

	_buildings.append({
		"building_id": bid,
		"asset_id": asset_id,
		"spec": bspec,
		"root": root,
		"world_pos": wpos,
		"yaw_deg": yaw_deg,
		"parts": part_nodes,
		"walk_body": walk_body,
		"solid_body": solid_body,
		"rail_body": rail_body,
		"cam_blocker_body": cam_blocker_body,
		"zone_1f": zone_1f,
		"zone_2f": zone_2f,
		"inner_bounds": Rect2(ix0, iz0, inner_sx, inner_sz),
		"room_center_xz": Vector2(inner_cx, inner_cz),
		"eave_y": eave_y,
		"doors": doors_list,
		"floor_1f_group": floor_1f_group,
		"floor_2f_group": floor_2f_group,
		"lights_1f": lights_1f,
		"lights_2f": lights_2f,
		"wall_vis": wall_vis_state,
		"floor_idx": -1,
		"switch_up_y": sw_up_y,
		"switch_down_y": sw_down_y,
		"fresh_mid_y": fr_mid_y,
	})


func _create_floor_zone(parent: Node3D, zname: String, center: Vector3, sz: Vector3) -> Area3D:
	var area := Area3D.new()
	area.name = zname
	area.position = center
	area.monitoring = true
	area.monitorable = false
	area.collision_layer = 0
	area.collision_mask = LAYER_PLAYER
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = sz
	cs.shape = bx
	area.add_child(cs)
	parent.add_child(area)
	return area


# ---------------------------------------------------------------------------
# Auto-Opening Double-Leaf Hinged Doors
# ---------------------------------------------------------------------------
func _build_auto_door(root: Node3D, bid: String, dspec: Dictionary) -> Dictionary:
	var did := str(dspec.get("id", "door"))
	var floor_idx := int(dspec.get("floor_idx", 0))
	var hinge_l := _arr_to_v3(dspec.get("hinge_local", [0, 0, 0]) as Array)
	var leaf_sz := _arr_to_v3(dspec.get("leaf_size", [1.28, 2.24, 0.08]) as Array)
	var total_w := leaf_sz.x
	var door_h := leaf_sz.y
	var door_thick := 0.056
	var swing_deg := float(dspec.get("swing_deg", 95.0))
	var trig_c := _arr_to_v3(dspec.get("trigger_center_local", [0, 1.2, 2.8]) as Array)
	var trig_sz := _arr_to_v3(dspec.get("trigger_size_local", [2.2, 2.5, 2.2]) as Array)
	trig_sz.z = maxf(trig_sz.z, 3.10) # Proactive trigger before party reaches threshold

	var center_x := hinge_l.x + total_w * 0.5
	var base_y := hinge_l.y
	var wall_z := hinge_l.z
	var door_side := str(dspec.get("side", "+Z"))

	var door_root := Node3D.new()
	door_root.name = "AutoDoor_%s" % did
	door_root.position = Vector3(center_x, base_y, wall_z)
	if door_side == "-Z":
		door_root.rotation_degrees.y = 180.0
	root.add_child(door_root)

	# Real Area3D Trigger
	var trig_area := Area3D.new()
	trig_area.name = "DoorTrigger_%s" % did
	var door_basis := Basis(Vector3.UP, deg_to_rad(180.0 if door_side == "-Z" else 0.0))
	trig_area.position = door_basis.inverse() * (trig_c - Vector3(center_x, base_y, wall_z))
	trig_area.monitoring = true
	trig_area.monitorable = false
	trig_area.collision_layer = 0
	trig_area.collision_mask = LAYER_PLAYER | LAYER_COMPANION
	var t_cs := CollisionShape3D.new()
	var t_bx := BoxShape3D.new()
	t_bx.size = trig_sz
	t_cs.shape = t_bx
	trig_area.add_child(t_cs)
	door_root.add_child(trig_area)

	# Closed-only light blocker (immediately disabled when triggered or open_ratio > 0.02 so sprinting never snags)
	var closed_blocker := StaticBody3D.new()
	closed_blocker.name = "DoorClosedBlocker_%s" % did
	closed_blocker.collision_layer = LAYER_SOLID
	closed_blocker.collision_mask = 0
	var cb_cs := CollisionShape3D.new()
	var cb_bx := BoxShape3D.new()
	cb_bx.size = Vector3(maxf(0.4, total_w - 0.16), door_h, door_thick)
	cb_cs.shape = cb_bx
	cb_cs.position = Vector3(0.0, door_h * 0.5, 0.0)
	closed_blocker.add_child(cb_cs)
	door_root.add_child(closed_blocker)

	# Double-leaf pivots (left swings +swing_deg inward -Z; right swings -swing_deg inward -Z)
	var leaf_w := (total_w - 0.04) * 0.5
	var hinge_left_node := Node3D.new()
	hinge_left_node.name = "HingeL"
	hinge_left_node.position = Vector3(-total_w * 0.5 + 0.01, 0.0, 0.0)
	door_root.add_child(hinge_left_node)
	_build_door_leaf_mesh(hinge_left_node, "LeafL", leaf_w, door_h, door_thick, 1.0)

	var hinge_right_node := Node3D.new()
	hinge_right_node.name = "HingeR"
	hinge_right_node.position = Vector3(total_w * 0.5 - 0.01, 0.0, 0.0)
	door_root.add_child(hinge_right_node)
	_build_door_leaf_mesh(hinge_right_node, "LeafR", leaf_w, door_h, door_thick, -1.0)

	return {
		"id": did,
		"building_id": bid,
		"floor_idx": floor_idx,
		"side": door_side,
		"door_root": door_root,
		"trig_area": trig_area,
		"closed_blocker_body": closed_blocker,
		"hinge_left": hinge_left_node,
		"hinge_right": hinge_right_node,
		"center_local": Vector3(center_x, base_y, wall_z),
		"trig_center_local": trig_c,
		"trig_size_local": trig_sz,
		"swing_deg": swing_deg,
		"open_ratio": 0.0,
		"hold_timer": 0.0,
	}


func _build_door_leaf_mesh(
	parent: Node3D,
	leaf_name: String,
	leaf_w: float,
	door_h: float,
	thick: float,
	dir_sign: float
) -> void:
	# dir_sign = +1 extends from x=0..+leaf_w; dir_sign = -1 extends from x=-leaf_w..0
	var st_wood := H.begin_st()
	var st_brass := H.begin_st()
	var cx := dir_sign * (leaf_w * 0.5)
	var handle_x := dir_sign * (leaf_w - 0.11)
	var hinge_x := dir_sign * 0.14

	# Solid oak plank base + vertical plank battens
	H._add_box(st_wood, Vector3(leaf_w - 0.01, door_h - 0.04, thick), Vector3(cx, door_h * 0.5, 0.0), 0.0, COL_OAK_MID)
	H._add_box(st_wood, Vector3(leaf_w - 0.02, 0.11, thick + 0.016), Vector3(cx, 0.16, 0.0), 0.0, COL_WALNUT_DARK)
	H._add_box(st_wood, Vector3(leaf_w - 0.02, 0.11, thick + 0.016), Vector3(cx, door_h - 0.18, 0.0), 0.0, COL_WALNUT_DARK)
	H._add_box(st_wood, Vector3(0.06, door_h - 0.08, thick + 0.012), Vector3(dir_sign * (leaf_w - 0.03), door_h * 0.5, 0.0), 0.0, COL_WALNUT)

	# Vertical plank seam grooves (raised trim strips)
	var n_strips := 3
	for i in range(n_strips):
		var frac := (float(i) + 1.0) / float(n_strips + 1)
		var sx := dir_sign * (leaf_w * frac)
		H._add_box(st_wood, Vector3(0.024, door_h - 0.36, thick + 0.008), Vector3(sx, door_h * 0.5, 0.0), 0.0, COL_OAK_DARK)

	# Small upper leaded peep-pane accent (palette cream glass + walnut muntins)
	if door_h >= 2.1:
		var pan_y := door_h * 0.68
		H._add_box(st_wood, Vector3(leaf_w * 0.56, 0.38, thick + 0.018), Vector3(cx, pan_y, 0.0), 0.0, COL_WALNUT_DARK)
		H._add_box(st_wood, Vector3(leaf_w * 0.44, 0.28, thick + 0.022), Vector3(cx, pan_y, 0.0), 0.0, Color("#F2DCA6"))

	# Forged iron strap hinges (both faces)
	for hy in [0.42, door_h - 0.44]:
		H._add_box(st_wood, Vector3(leaf_w * 0.44, 0.055, thick + 0.024), Vector3(hinge_x + dir_sign * (leaf_w * 0.12), hy, 0.0), 0.0, COL_IRON)

	# Brass latch plate + lever handle (both outside +Z and inside -Z)
	H._add_box(st_brass, Vector3(0.055, 0.18, thick + 0.026), Vector3(handle_x, 1.02, 0.0), 0.0, COL_BRASS)
	for z_sgn in [-1.0, 1.0]:
		H._add_box(st_brass, Vector3(0.11, 0.035, 0.045), Vector3(handle_x - dir_sign * 0.03, 1.02, z_sgn * (thick * 0.5 + 0.028)), 0.0, COL_BRASS)

	var mi_wood := H.commit_st(st_wood, leaf_name, parent, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	var mi_brass := H.commit_st(st_brass, leaf_name + "_Brass", parent, _brass_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_STATIC)
	if mi_wood != null:
		mi_wood.name = leaf_name
	if mi_brass != null:
		mi_brass.name = leaf_name + "_Brass"


# ---------------------------------------------------------------------------
# Per-Frame Zone, Door, CameraBlocker & Cutaway Logic
# ---------------------------------------------------------------------------
func _detect_player_floor_in_building(b: Dictionary, player_body: Node3D, prev_floor: int) -> int:
	if player_body == null or not is_instance_valid(player_body):
		return -1
	var root := b["root"] as Node3D
	var local_p := root.to_local(player_body.global_position)
	var ib := b["inner_bounds"] as Rect2
	var eave_y := float(b["eave_y"])

	var pad_xz := 0.04
	var in_xz := (
		local_p.x >= ib.position.x - pad_xz
		and local_p.x <= ib.end.x + pad_xz
		and local_p.z >= ib.position.y - pad_xz
		and local_p.z <= ib.end.y + pad_xz
	)
	var in_y := (local_p.y >= -0.10 and local_p.y <= eave_y + 0.15)

	var z1 := b["zone_1f"] as Area3D
	var z2 := b["zone_2f"] as Area3D
	var ov_1f := z1 != null and z1.is_inside_tree() and z1.overlaps_body(player_body)
	var ov_2f := z2 != null and z2.is_inside_tree() and z2.overlaps_body(player_body)

	if not (in_xz and in_y):
		# Outside inner bounds (including plaza or 2F exterior balcony)
		return -1

	if not (in_xz or ov_1f or ov_2f):
		return -1

	var sw_up := float(b.get("switch_up_y", FLOOR_SWITCH_UP_Y))
	var sw_down := float(b.get("switch_down_y", FLOOR_SWITCH_DOWN_Y))
	var fr_mid := float(b.get("fresh_mid_y", 1.95))

	if prev_floor == 1:
		return 0 if local_p.y <= sw_down else 1
	elif prev_floor == 0:
		return 1 if local_p.y >= sw_up else 0
	else:
		# Fresh entry into building: decide floor by vertical height (or Area3D overlap)
		if local_p.y >= fr_mid or (ov_2f and not ov_1f):
			return 1
		return 0


func _step_building_doors(b: Dictionary, dt: float, party_bodies: Array[Node3D]) -> void:
	var root := b["root"] as Node3D
	for d_v in (b.get("doors", []) as Array):
		var d := d_v as Dictionary
		var trig_area := d["trig_area"] as Area3D
		var trig_c := d["trig_center_local"] as Vector3
		var trig_sz := d["trig_size_local"] as Vector3

		var someone_near := false
		for pb in party_bodies:
			if trig_area != null and trig_area.is_inside_tree() and trig_area.overlaps_body(pb):
				someone_near = true
				break
			var lp := root.to_local(pb.global_position)
			var dx := absf(lp.x - trig_c.x)
			var dz := absf(lp.z - trig_c.z)
			var dy := absf((lp.y + 0.70) - trig_c.y)
			if dx <= trig_sz.x * 0.5 and dz <= trig_sz.z * 0.5 and dy <= trig_sz.y * 0.5 + 0.35:
				someone_near = true
				break

		var open_ratio := float(d["open_ratio"])
		var hold_timer := float(d["hold_timer"])
		if someone_near:
			hold_timer = DOOR_HOLD_SEC
			open_ratio = move_toward(open_ratio, 1.0, dt / DOOR_OPEN_SEC)
		else:
			if hold_timer > 0.0:
				hold_timer = maxf(0.0, hold_timer - dt)
			else:
				open_ratio = move_toward(open_ratio, 0.0, dt / DOOR_CLOSE_SEC)

		d["open_ratio"] = open_ratio
		d["hold_timer"] = hold_timer

		var smooth := open_ratio * open_ratio * (3.0 - 2.0 * open_ratio)
		var swing := float(d["swing_deg"]) * smooth
		(d["hinge_left"] as Node3D).rotation_degrees.y = swing
		(d["hinge_right"] as Node3D).rotation_degrees.y = -swing

		var blocker := d["closed_blocker_body"] as StaticBody3D
		if blocker != null:
			blocker.collision_layer = 0 if (someone_near or open_ratio > 0.02) else LAYER_SOLID


func _update_building_cam_blocker(b: Dictionary, player_body: Node3D, is_inside: bool) -> void:
	var cb := b["cam_blocker_body"] as StaticBody3D
	if cb == null:
		return
	if is_inside:
		cb.collision_layer = 0
		return
	var near_door := false
	if player_body != null and is_instance_valid(player_body):
		var root := b["root"] as Node3D
		var lp := root.to_local(player_body.global_position)
		for d_v in (b.get("doors", []) as Array):
			var dc := (d_v as Dictionary)["center_local"] as Vector3
			if absf(lp.y - dc.y) <= 1.8 and Vector2(lp.x - dc.x, lp.z - dc.z).length() <= 2.40:
				near_door = true
				break
	cb.collision_layer = 0 if near_door else LAYER_CAMERA_WALL


func _apply_building_visibility(b: Dictionary, player_cam: Camera3D) -> void:
	var floor_idx := int(b["floor_idx"])
	var parts := b["parts"] as Dictionary
	var wall_vis := b["wall_vis"] as Dictionary
	var f1_grp := b["floor_1f_group"] as Node3D
	var f2_grp := b["floor_2f_group"] as Node3D
	var l1_grp := b["lights_1f"] as Node3D
	var l2_grp := b["lights_2f"] as Node3D
	var root := b["root"] as Node3D

	if floor_idx < 0:
		# OUTSIDE: Show complete building (roof, 1F/2F walls, balcony, stairs, and warm interiors seen through real windows)
		for pk in parts.keys():
			var pn := parts[pk] as Node3D
			if pn != null and is_instance_valid(pn):
				pn.visible = true
		for wk in wall_vis.keys():
			wall_vis[wk] = true
		if f1_grp != null: f1_grp.visible = true
		if f2_grp != null: f2_grp.visible = true
		if l1_grp != null: l1_grp.visible = true
		if l2_grp != null: l2_grp.visible = true
		for d_v in (b.get("doors", []) as Array):
			((d_v as Dictionary)["door_root"] as Node3D).visible = true
		return

	# Calculate camera direction in building local XZ space from room center
	var cam_dir_xz := Vector2(0.0, 1.0)
	if player_cam != null and is_instance_valid(player_cam):
		var cam_loc := root.to_local(player_cam.global_position)
		var rc := b["room_center_xz"] as Vector2
		var v := Vector2(cam_loc.x - rc.x, cam_loc.z - rc.y)
		if v.length_squared() > 0.001:
			cam_dir_xz = v.normalized()

	var wall_normals := {
		"north": Vector2(0.0, -1.0),
		"south": Vector2(0.0, 1.0),
		"west": Vector2(-1.0, 0.0),
		"east": Vector2(1.0, 0.0),
	}

	if floor_idx == 0:
		# INSIDE 1F: Hide roof, 2F slab, 2F walls, 2F interior, and overhanging 2F front/wrap balcony
		_set_part_vis(parts, "roof", false)
		_set_part_vis(parts, "floor_2f_slab", false)
		_set_part_vis(parts, "wall_2f_stub", false)
		for side_k: String in ["north", "south", "west", "east"]:
			_set_part_vis(parts, "wall_2f_" + side_k, false)
			wall_vis["wall_2f_" + side_k] = false
		_set_part_vis(parts, "exterior_stair_balcony", false)
		_set_part_vis(parts, "exterior_balcony_2f", false)
		_set_part_vis(parts, "exterior_porch_balcony", false)
		_set_part_vis(parts, "exterior_stair", true)

		_set_part_vis(parts, "floor_1f_base", true)
		_set_part_vis(parts, "wall_1f_stub", true)
		_set_part_vis(parts, "interior_stair", true)
		if f1_grp != null: f1_grp.visible = true
		if f2_grp != null: f2_grp.visible = false
		if l1_grp != null: l1_grp.visible = true
		if l2_grp != null: l2_grp.visible = false

		for side_k: String in ["north", "south", "west", "east"]:
			var wname := "wall_1f_" + side_k
			var vis_w := _eval_wall_hysteresis(bool(wall_vis[wname]), (wall_normals[side_k] as Vector2).dot(cam_dir_xz))
			wall_vis[wname] = vis_w
			_set_part_vis(parts, wname, vis_w)

		for d_v in (b.get("doors", []) as Array):
			var dd := d_v as Dictionary
			var droot := dd["door_root"] as Node3D
			var dside_sfx := "north" if str(dd.get("side", "+Z")) == "-Z" else "south"
			droot.visible = bool(wall_vis.get("wall_1f_" + dside_sfx, true)) if int(dd["floor_idx"]) == 0 else false
	else:
		# INSIDE 2F: Hide roof; keep 1F completely visible through stairwell; cutaway 2F & matching 1F walls
		_set_part_vis(parts, "roof", false)
		_set_part_vis(parts, "floor_1f_base", true)
		_set_part_vis(parts, "wall_1f_stub", true)
		_set_part_vis(parts, "interior_stair", true)
		_set_part_vis(parts, "floor_2f_slab", true)
		_set_part_vis(parts, "wall_2f_stub", true)
		_set_part_vis(parts, "exterior_stair_balcony", true)
		_set_part_vis(parts, "exterior_balcony_2f", true)
		_set_part_vis(parts, "exterior_porch_balcony", true)
		_set_part_vis(parts, "exterior_stair", true)
		if f1_grp != null: f1_grp.visible = true
		if f2_grp != null: f2_grp.visible = true
		if l1_grp != null: l1_grp.visible = true
		if l2_grp != null: l2_grp.visible = true

		for side_k: String in ["north", "south", "west", "east"]:
			var w2 := "wall_2f_" + side_k
			var w1 := "wall_1f_" + side_k
			var vis_w := _eval_wall_hysteresis(bool(wall_vis[w2]), (wall_normals[side_k] as Vector2).dot(cam_dir_xz))
			wall_vis[w2] = vis_w
			wall_vis[w1] = vis_w
			_set_part_vis(parts, w2, vis_w)
			_set_part_vis(parts, w1, vis_w)

		for d_v in (b.get("doors", []) as Array):
			var dd := d_v as Dictionary
			var droot := dd["door_root"] as Node3D
			var dside_sfx := "north" if str(dd.get("side", "+Z")) == "-Z" else "south"
			var wkey := ("wall_1f_" if int(dd["floor_idx"]) == 0 else "wall_2f_") + dside_sfx
			droot.visible = bool(wall_vis.get(wkey, true))


func _eval_wall_hysteresis(prev_vis: bool, dot_v: float) -> bool:
	if dot_v > CUTAWAY_HIDE_DOT:
		return false
	if dot_v < CUTAWAY_SHOW_DOT:
		return true
	return prev_vis


func _set_part_vis(parts: Dictionary, key: String, vis: bool) -> void:
	if parts.has(key):
		var n := parts[key] as Node3D
		if n != null and is_instance_valid(n):
			n.visible = vis


func _is_part_visible(b: Dictionary, key: String) -> bool:
	var parts := b.get("parts", {}) as Dictionary
	if parts.has(key):
		var n := parts[key] as Node3D
		if n != null and is_instance_valid(n):
			return n.visible
	return false


# ---------------------------------------------------------------------------
# Sample 1A: Round 24 Grand Morningwind Tavern (plaza_house_02 / b_grand_tavern_r24)
# ---------------------------------------------------------------------------
func _populate_grand_tavern_interior(
	_root: Node3D,
	wpos: Vector3,
	yaw_deg: float,
	rot_b: Basis,
	f1_grp: Node3D,
	f2_grp: Node3D,
	l1_grp: Node3D,
	l2_grp: Node3D,
	solid_body: StaticBody3D,
	part_nodes: Dictionary
) -> void:
	const Y1F := 0.12
	const Y2F := 3.64
	const BID := "plaza_house_02"

	# 1F 2x2 Dining Zone (4 Banquet Tables over woven rugs, >= 1.50m aisles & >= 1.84m Central Avenue)
	_place_tavern_prop("r22_tav_banquet_table", "Grand1F_Table_SW", Vector3(-3.92, Y1F, 2.08), 90.0, f1_grp, solid_body, Vector3(1.68, 1.04, 2.16), wpos, rot_b, yaw_deg)
	_place_tavern_prop("r22_tav_banquet_table", "Grand1F_Table_NW", Vector3(-3.92, Y1F, -2.36), 90.0, f1_grp, solid_body, Vector3(1.68, 1.04, 2.16), wpos, rot_b, yaw_deg)
	_place_tavern_prop("r22_tav_banquet_table", "Grand1F_Table_CS", Vector3(-0.72, Y1F, 2.08), 90.0, f1_grp, solid_body, Vector3(1.68, 1.04, 2.16), wpos, rot_b, yaw_deg)
	_place_tavern_prop("r22_tav_banquet_table", "Grand1F_Table_CN", Vector3(-0.72, Y1F, -2.36), 90.0, f1_grp, solid_body, Vector3(1.68, 1.04, 2.16), wpos, rot_b, yaw_deg)

	# 1F Grand NE Bar Area (all 3 -Z canyon windows unblocked along North promenade!)
	_place_tavern_prop("r22_tav_bar_counter", "Grand1F_BarCounter", Vector3(3.40, Y1F, -3.80), 0.0, f1_grp, solid_body, Vector3(2.88, 1.52, 1.12), wpos, rot_b, yaw_deg)
	_place_tavern_prop("r22_tav_bottle_shelf", "Grand1F_BottleShelf_1", Vector3(5.92, Y1F, -4.04), -90.0, f1_grp, solid_body, Vector3(0.72, 2.40, 1.84), wpos, rot_b, yaw_deg)
	_place_tavern_prop("r22_tav_bottle_shelf", "Grand1F_BottleShelf_2", Vector3(5.92, Y1F, -2.16), -90.0, f1_grp, solid_body, Vector3(0.72, 2.40, 1.84), wpos, rot_b, yaw_deg)
	_place_tavern_prop("r22_tav_barrel_rack", "Grand1F_BarrelRack_SE", Vector3(5.80, Y1F, 4.06), -90.0, f1_grp, solid_body, Vector3(0.96, 2.04, 1.88), wpos, rot_b, yaw_deg)
	_place_tavern_prop("r22_tav_barrel_rack", "Grand1F_BarrelRack_W", Vector3(-5.80, Y1F, 0.00), 90.0, f1_grp, solid_body, Vector3(0.96, 2.04, 1.88), wpos, rot_b, yaw_deg)

	# 1F East Hearth Lounge (+X Wall)
	_place_tavern_prop("r22_tav_fireplace", "Grand1F_Fireplace", Vector3(5.70, Y1F, 0.98), -90.0, f1_grp, solid_body, Vector3(1.16, 2.60, 1.88), wpos, rot_b, yaw_deg)

	# 1F Woven Rugs, Barstools, Inn Bell/Ledger, Wine Barrels/Crates, Hearth Embers, Cauldron & Bench
	var st_1f := H.begin_st()
	var st_ember := H.begin_st()
	var st_brass := H.begin_st()

	# Woven crimson-and-gold banquet carpets, central runner, welcome mat & hearth rug
	_emit_framed_rug(st_1f, Vector2(-3.92, -0.14), Vector2(2.40, 7.10), Y1F, COL_RUG_RED, COL_RUG_GOLD)
	_emit_framed_rug(st_1f, Vector2(-0.72, -0.14), Vector2(2.40, 7.10), Y1F, COL_RUG_RED, COL_RUG_GOLD)
	_emit_framed_rug(st_1f, Vector2(1.04, 0.70), Vector2(1.36, 7.60), Y1F, Color("#7A2020"), COL_RUG_GOLD)
	_emit_framed_rug(st_1f, Vector2(0.0, 4.55), Vector2(2.20, 0.78), Y1F, Color("#613B22"), COL_RUG_GOLD)
	_emit_framed_rug(st_1f, Vector2(4.46, 0.98), Vector2(1.20, 2.30), Y1F, Color("#7A2B1D"), COL_RUG_GOLD)

	# 4 Wooden Barstools cleanly along +Z customer front of BarCounter (Z=-3.04 -> >=1.52m to Stair!)
	for sx in [2.36, 3.06, 3.76, 4.46]:
		var sp := Vector3(sx, Y1F, -3.04)
		H._add_box(st_1f, Vector3(0.38, 0.07, 0.38), sp + Vector3(0.0, 0.58, 0.0), 0.0, COL_OAK_WARM)
		H._add_box(st_1f, Vector3(0.30, 0.05, 0.30), sp + Vector3(0.0, 0.22, 0.0), 0.0, COL_WALNUT)
		for lx in [-0.12, 0.12]:
			for lz in [-0.12, 0.12]:
				H._add_box(st_1f, Vector3(0.05, 0.56, 0.05), sp + Vector3(lx, 0.28, lz), 0.0, COL_OAK_DARK)
		_add_local_box_collider(solid_body, "Grand1F_Stool_%.2f" % sx, sp + Vector3(0.0, 0.32, 0.0), Vector3(0.40, 0.64, 0.40))

	# Stacked oak wine barrels & crates beside BarrelRack_SE and inside NE Bar corner
	for bp_v in [
		[Vector3(5.06, Y1F, 4.62), 0.48, 0.56, 12.0],
		[Vector3(4.56, Y1F, 4.68), 0.42, 0.48, -18.0],
		[Vector3(5.16, Y1F, -4.64), 0.46, 0.58, 8.0],
		[Vector3(-5.80, Y1F, -4.56), 0.48, 0.56, -15.0],
	]:
		var bpos := bp_v[0] as Vector3
		var bsz := float(bp_v[1])
		var bh := float(bp_v[2])
		var byaw := float(bp_v[3])
		H._add_box(st_1f, Vector3(bsz, bh, bsz), bpos + Vector3(0.0, bh * 0.5, 0.0), byaw, COL_OAK_MID)
		H._add_box(st_1f, Vector3(bsz + 0.03, 0.06, bsz + 0.03), bpos + Vector3(0.0, bh * 0.24, 0.0), byaw, COL_IRON)
		H._add_box(st_1f, Vector3(bsz + 0.03, 0.06, bsz + 0.03), bpos + Vector3(0.0, bh * 0.76, 0.0), byaw, COL_IRON)
		_add_local_box_collider(solid_body, "Grand1F_Cask_%.2f_%.2f" % [bpos.x, bpos.z], bpos + Vector3(0.0, bh * 0.5, 0.0), Vector3(bsz + 0.06, bh, bsz + 0.06), byaw)

	# Hearth logs, embers & sparks inside East Fireplace (mouth facing -X at X=5.30, Z=0.98)
	H._add_box(st_1f, Vector3(0.48, 0.12, 0.20), Vector3(5.32, Y1F + 0.14, 0.94), 16.0, COL_WALNUT_DARK)
	H._add_box(st_1f, Vector3(0.44, 0.12, 0.18), Vector3(5.34, Y1F + 0.20, 1.04), -20.0, COL_WALNUT_DARK)
	H._add_box(st_ember, Vector3(0.32, 0.22, 0.26), Vector3(5.34, Y1F + 0.28, 0.98), 0.0, Color("#FF7A1C"))
	H._add_box(st_ember, Vector3(0.18, 0.30, 0.16), Vector3(5.32, Y1F + 0.40, 0.98), 0.0, Color("#FFD25A"))
	_spawn_hearth_sparks(f1_grp, "Grand1F_HearthSparks", Vector3(5.32, Y1F + 0.34, 0.98))

	# Cast-iron simmering cauldron & stacked firewood + cozy side bench by East Hearth
	var pot_c := Vector3(5.68, Y1F, -0.22)
	H._add_box(st_1f, Vector3(0.56, 0.06, 0.56), pot_c + Vector3(0.0, 0.03, 0.0), 0.0, Color("#5A5B5F"))
	H._add_box(st_1f, Vector3(0.42, 0.28, 0.42), pot_c + Vector3(0.0, 0.22, 0.0), 0.0, COL_IRON)
	H._add_box(st_1f, Vector3(0.32, 0.04, 0.32), pot_c + Vector3(0.0, 0.37, 0.0), 0.0, Color("#D88C28"))
	_add_local_box_collider(solid_body, "Grand1F_CauldronCol", pot_c + Vector3(0.0, 0.22, 0.0), Vector3(0.54, 0.50, 0.54))

	# Stacked firewood rack & cozy side bench South of Hearth (X=+5.44, Z=+2.44)
	var hb_p := Vector3(5.48, Y1F, 2.42)
	H._add_box(st_1f, Vector3(0.52, 0.08, 0.92), hb_p + Vector3(0.0, 0.42, 0.0), 0.0, COL_OAK_WARM)
	H._add_box(st_1f, Vector3(0.42, 0.38, 0.12), hb_p + Vector3(0.0, 0.19, -0.34), 0.0, COL_WALNUT)
	H._add_box(st_1f, Vector3(0.42, 0.38, 0.12), hb_p + Vector3(0.0, 0.19, 0.34), 0.0, COL_WALNUT)
	_add_local_box_collider(solid_body, "Grand1F_HearthBenchCol", hb_p + Vector3(0.0, 0.24, 0.0), Vector3(0.54, 0.48, 0.94))
	# Firewood logs tucked next to hearth plinth
	for ly in [0.10, 0.22]:
		for lz_off in [-0.14, 0.0, 0.14]:
			H._add_box(st_1f, Vector3(0.44, 0.11, 0.11), Vector3(5.26, Y1F + ly, -0.18 + lz_off), 4.0, COL_WALNUT_DARK)

	# Brass Inn Service Bell, Guest Ledger & Pewter Mugs on BarCounter top
	H._add_box(st_brass, Vector3(0.16, 0.10, 0.16), Vector3(4.36, Y1F + 1.02, -3.44), 0.0, COL_BRASS)
	H._add_box(st_1f, Vector3(0.36, 0.05, 0.26), Vector3(3.96, Y1F + 1.00, -3.44), -6.0, Color("#EFE3CA"))
	H._add_box(st_brass, Vector3(0.12, 0.16, 0.12), Vector3(2.48, Y1F + 1.04, -3.48), 0.0, Color("#C99A3B"))
	H._add_box(st_brass, Vector3(0.12, 0.16, 0.12), Vector3(2.74, Y1F + 1.04, -3.46), 0.0, Color("#C99A3B"))

	H.commit_st(st_1f, "Grand1F_DecorMesh", f1_grp, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(st_brass, "Grand1F_BrassMesh", f1_grp, _brass_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(st_ember, "Grand1F_EmberMesh", f1_grp, _ember_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)

	# Twin 8-Candle Brass Chandeliers parented to Floor_2F group (hide cleanly on 1F cutaway!)
	var st_ch_arch := H.begin_st()
	var st_ch_brass := H.begin_st()
	var st_ch_ember := H.begin_st()
	_emit_chandelier(st_ch_arch, st_ch_brass, st_ch_ember, Vector3(-2.34, Y1F + 3.24, -0.12), 0.64)
	_emit_chandelier(st_ch_arch, st_ch_brass, st_ch_ember, Vector3(0.96, Y1F + 3.24, -0.12), 0.64)
	H.commit_st(st_ch_arch, "Grand1F_ChandelierArch", f2_grp, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(st_ch_brass, "Grand1F_ChandelierBrass", f2_grp, _brass_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(st_ch_ember, "Grand1F_ChandelierEmber", f2_grp, _ember_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)

	# Wall Decor (Shields, Banners, Wooden Mug Shelves & Warm Sconces attached to their walls)
	_attach_wall_decor_to_part(part_nodes, "wall_1f_north", "shield", Vector3(4.20, Y1F + 2.28, -4.92), 0.0)
	_attach_wall_decor_to_part(part_nodes, "wall_1f_north", "banner", Vector3(-2.90, Y1F + 2.10, -4.92), 0.0)
	_attach_wall_decor_to_part(part_nodes, "wall_1f_north", "banner", Vector3(0.26, Y1F + 2.10, -4.92), 0.0)
	_attach_wall_decor_to_part(part_nodes, "wall_1f_north", "shelf", Vector3(4.56, Y1F + 1.56, -4.90), 0.0)
	_attach_wall_decor_to_part(part_nodes, "wall_1f_west", "shield", Vector3(-6.20, Y1F + 2.34, 0.00), 90.0)
	_attach_wall_decor_to_part(part_nodes, "wall_1f_east", "shield", Vector3(6.18, Y1F + 2.48, 0.98), -90.0)

	_attach_wall_sconce_to_part(part_nodes, "wall_1f_north", Vector3(-2.90, Y1F + 2.58, -4.90), 0.0)
	_attach_wall_sconce_to_part(part_nodes, "wall_1f_north", Vector3(0.26, Y1F + 2.58, -4.90), 0.0)
	_attach_wall_sconce_to_part(part_nodes, "wall_1f_north", Vector3(3.40, Y1F + 2.25, -4.90), 0.0)
	_attach_wall_sconce_to_part(part_nodes, "wall_1f_west", Vector3(-6.20, Y1F + 2.25, -0.90), 90.0)
	_attach_wall_sconce_to_part(part_nodes, "wall_1f_west", Vector3(-6.20, Y1F + 2.25, 0.90), 90.0)
	_attach_wall_sconce_to_part(part_nodes, "wall_1f_east", Vector3(6.20, Y1F + 2.25, -3.10), -90.0)
	_attach_wall_sconce_to_part(part_nodes, "wall_1f_south", Vector3(-3.82, Y1F + 2.30, 4.90), 180.0)
	_attach_wall_sconce_to_part(part_nodes, "wall_1f_south", Vector3(3.82, Y1F + 2.30, 4.90), 180.0)

	# 6 Lively 1F Tavern NPCs
	_spawn_indoor_npc(
		"innkeeper_marta", "掌柜玛尔塔", "innkeeper_marta",
		"villager_04_woman_rose.glb", "res://assets/voxel_r11/chars_vox/npc_villager_f_vox.glb",
		Vector3(3.40, Y1F, -4.68), 0.0, f1_grp, wpos, rot_b, yaw_deg, BID, 0,
		[
			"欢迎光临晨风大酒馆！推开落地窗就是西峡谷和七孔石桥，先点杯麦酒歇歇脚吧。",
			"楼上三间暖和的橡木客房和观景露台都收拾好了，随时欢迎旅人休息。"
		],
		Vector3(3.40, Y1F, -2.56),
		2.45
	)
	_spawn_indoor_npc(
		"tavern_patron_gray", "老水手·格雷", "tavern_patron",
		"villager_08_diner.glb", "res://assets/voxel_r11/chars_vox/npc_villager_m_vox.glb",
		Vector3(-2.68, Y1F, 2.28), -105.0, f1_grp, wpos, rot_b, yaw_deg, BID, 0,
		[
			"哈哈，站在北窗前就能直接看见河谷麦田和远山，比 0 米码头的海风舒服多了！",
			"今晚的炖肉刚下锅，配上酿酒窖的新桶麦酒才叫畅快。"
		],
		null, 1.85
	)
	_spawn_indoor_npc(
		"tavern_patron_bryn", "吟游诗人·布林", "tavern_bard",
		"villager_01_traveler.glb", "res://assets/voxel_r11/chars_vox/npc_villager_m_vox.glb",
		Vector3(0.56, Y1F, 2.18), -115.0, f1_grp, wpos, rot_b, yaw_deg, BID, 0,
		[
			"我正在为《风铃高台的日落》谱最后一段和弦，广场喷泉的风声正好合拍。",
			"等你们去了二楼峡谷露台，说不定能找到更多旅途的灵感。"
		],
		null, 1.85
	)
	_spawn_indoor_npc(
		"tavern_patron_helen", "香料商·海伦", "tavern_patron",
		"villager_07_florist.glb", "res://assets/voxel_r11/chars_vox/npc_villager_f_vox.glb",
		Vector3(-2.68, Y1F, -2.30), -95.0, f1_grp, wpos, rot_b, yaw_deg, BID, 0,
		[
			"我的驼队刚走过七孔石桥进城，坐在北面长桌前正好能看着车夫卸货。",
			"风铃镇的面包和肉桂蜜酒，整个西境都找不出第二家这么香的。"
		],
		null, 1.85
	)
	_spawn_indoor_npc(
		"tavern_patron_tomas", "石桥匠·托马斯", "tavern_patron",
		"villager_05_craftsman.glb", "res://assets/voxel_r11/chars_vox/npc_villager_m_vox.glb",
		Vector3(2.60, Y1F, -2.44), 175.0, f1_grp, wpos, rot_b, yaw_deg, BID, 0,
		[
			"西崖那座七孔石桥的拱券还是我带徒弟们修的，坐在这吧台还能望见半边桥影。",
			"玛尔塔柜台边留着好几瓶陈年葡萄酿，干完活总得喝上一杯。"
		],
		null, 1.85
	)
	_spawn_indoor_npc(
		"tavern_patron_elise", "冒险者·艾莉丝", "tavern_patron",
		"villager_03_merchant.glb", "res://assets/voxel_r11/chars_vox/npc_villager_f_vox.glb",
		Vector3(4.52, Y1F, 0.98), 90.0, f1_grp, wpos, rot_b, yaw_deg, BID, 0,
		[
			"壁炉边烤火最解乏了，待会儿我打算顺着大风车台阶上去看看圣堂风景。",
			"听说东边林地里最近有不少史莱姆，出门前记得把补给带够。"
		],
		null, 1.85
	)

	# 1F Inn Rest Service Point (by East end of bar counter & Brass Bell)
	var rest_1f_local := Vector3(4.52, Y1F, -2.62)
	_interactables.append({
		"id": "tavern_inn_rest_1f",
		"kind": "tavern_inn_rest",
		"building_id": BID,
		"floor_idx": 0,
		"name": "晨风旅馆休息",
		"label": "[E] 晨风旅馆休息（回复全队 HP/MP）",
		"local_pos": rest_1f_local,
		"world_pos": wpos + rot_b * rest_1f_local,
		"radius": 1.45,
		"max_dy": 1.6,
		"cost_gold": 0,
		"enabled": true,
	})

	# 1F Steady Warm Interior Lights (5 balanced OmniLights across the 12.56x10m hall)
	_add_omni(l1_grp, "Grand1F_ChandelierW_Omni", Vector3(-2.34, Y1F + 2.45, -0.12), Color("#FFD79A"), 1.65, 9.5, 1.35)
	_add_omni(l1_grp, "Grand1F_ChandelierC_Omni", Vector3(0.96, Y1F + 2.45, -0.12), Color("#FFD79A"), 1.65, 9.5, 1.35)
	_add_omni(l1_grp, "Grand1F_Hearth_Omni", Vector3(4.75, Y1F + 1.30, 0.98), Color("#FF9E48"), 1.60, 6.2, 1.45)
	_add_omni(l1_grp, "Grand1F_Bar_Omni", Vector3(3.40, Y1F + 2.05, -3.50), Color("#FFCA7A"), 1.35, 6.5, 1.45)
	_add_omni(l1_grp, "Grand1F_Daylight_Omni", Vector3(-1.80, Y1F + 1.85, 3.40), Color("#FFF3DC"), 1.15, 7.5, 1.40)

	# 2F Guest Rooms, Canyon Lounge, Stairwell Balustrade & Balcony/Terrace Accents (Y2F = 3.64m)
	_place_tavern_prop("r22_tav_guest_bed", "Grand2F_Bed_SW", Vector3(-3.74, Y2F, 2.72), 90.0, f2_grp, solid_body, Vector3(2.04, 1.24, 1.52), wpos, rot_b, yaw_deg)
	_place_tavern_prop("r22_tav_nightstand_desk", "Grand2F_Desk_SW", Vector3(-4.28, Y2F, 1.54), 90.0, f2_grp, solid_body, Vector3(0.96, 1.16, 0.84), wpos, rot_b, yaw_deg)
	_place_tavern_prop("r22_tav_guest_bed", "Grand2F_Bed_NW", Vector3(-3.74, Y2F, -2.72), 90.0, f2_grp, solid_body, Vector3(2.04, 1.24, 1.52), wpos, rot_b, yaw_deg)
	_place_tavern_prop("r22_tav_nightstand_desk", "Grand2F_Desk_NW", Vector3(-4.28, Y2F, -1.54), 90.0, f2_grp, solid_body, Vector3(0.96, 1.16, 0.84), wpos, rot_b, yaw_deg)
	_place_tavern_prop("r22_tav_guest_bed", "Grand2F_Bed_Mid", Vector3(-0.44, Y2F, 1.02), 0.0, f2_grp, solid_body, Vector3(1.52, 1.24, 2.04), wpos, rot_b, yaw_deg)
	_place_tavern_prop("r22_tav_nightstand_desk", "Grand2F_Desk_Mid", Vector3(-0.72, Y2F, 2.46), 0.0, f2_grp, solid_body, Vector3(0.96, 1.16, 0.84), wpos, rot_b, yaw_deg)
	_place_tavern_prop("r22_tav_wardrobe_chest", "Grand2F_Wardrobe_NE", Vector3(5.84, Y2F, -2.70), -90.0, f2_grp, solid_body, Vector3(0.88, 2.00, 2.20), wpos, rot_b, yaw_deg)
	_place_tavern_prop("r22_tav_wardrobe_chest", "Grand2F_Wardrobe_SE", Vector3(5.84, Y2F, 3.86), -90.0, f2_grp, solid_body, Vector3(0.88, 2.00, 2.20), wpos, rot_b, yaw_deg)

	# 2F Canyon Lounge Seating overlooking W2_N2 & NW Canyon Terrace, Rugs, Plants & Floor Lanterns
	var st_2f := H.begin_st()
	var st_2f_ember := H.begin_st()
	var st_2f_brass := H.begin_st()

	_emit_framed_rug(st_2f, Vector2(-3.74, 2.45), Vector2(2.60, 2.50), Y2F, COL_RUG_BLUE, COL_RUG_GOLD)
	_emit_framed_rug(st_2f, Vector2(-3.74, -2.45), Vector2(2.60, 2.50), Y2F, COL_RUG_SAGE, COL_RUG_GOLD)
	_emit_framed_rug(st_2f, Vector2(-0.46, 1.15), Vector2(2.20, 3.10), Y2F, COL_RUG_RED, COL_RUG_GOLD)
	_emit_framed_rug(st_2f, Vector2(-0.46, -2.78), Vector2(2.20, 2.00), Y2F, COL_RUG_SAGE, COL_RUG_GOLD)

	# 2F Canyon Lounge Table + 4 Oak Stools + Warm Brass Table Lantern
	var cl_p := Vector3(-0.46, Y2F, -2.78)
	H._add_box(st_2f, Vector3(0.96, 0.08, 0.96), cl_p + Vector3(0.0, 0.72, 0.0), 0.0, COL_OAK_WARM)
	H._add_box(st_2f, Vector3(0.18, 0.66, 0.18), cl_p + Vector3(0.0, 0.34, 0.0), 0.0, COL_WALNUT)
	H._add_box(st_2f, Vector3(0.46, 0.06, 0.46), cl_p + Vector3(0.0, 0.03, 0.0), 0.0, COL_WALNUT_DARK)
	H._add_box(st_2f_brass, Vector3(0.14, 0.18, 0.14), cl_p + Vector3(0.0, 0.85, 0.0), 0.0, COL_BRASS)
	H._add_box(st_2f_ember, Vector3(0.09, 0.10, 0.09), cl_p + Vector3(0.0, 0.85, 0.0), 0.0, Color("#FFE28A"))
	for off_v in [Vector3(-0.56, 0.0, 0.0), Vector3(0.56, 0.0, 0.0), Vector3(0.0, 0.0, -0.56), Vector3(0.0, 0.0, 0.56)]:
		var sp2 := cl_p + (off_v as Vector3)
		H._add_box(st_2f, Vector3(0.32, 0.06, 0.32), sp2 + Vector3(0.0, 0.44, 0.0), 0.0, COL_OAK_MID)
		H._add_box(st_2f, Vector3(0.14, 0.42, 0.14), sp2 + Vector3(0.0, 0.21, 0.0), 0.0, COL_WALNUT)
	_add_local_box_collider(solid_body, "Grand2F_CanyonLoungeCol", cl_p + Vector3(0.0, 0.42, 0.0), Vector3(1.36, 0.84, 1.36))

	# Lush potted plants & warm floor lanterns inside 2F & outer corners of 2F balconies (keeping doors clear!)
	for pp_v in [
		[Vector3(-5.85, Y2F, -4.55), 0.96],
		[Vector3(-5.85, Y2F, 4.55), 0.96],
		[Vector3(4.02, Y2F, -1.96), 0.88],
		[Vector3(4.05, Y2F, 4.55), 0.92],
		[Vector3(-5.12, Y2F, 5.76), 0.82],
		[Vector3(5.12, Y2F, 5.76), 0.82],
		[Vector3(-5.12, Y2F, -5.96), 0.84],
	]:
		_emit_potted_plant(st_2f, pp_v[0] as Vector3, float(pp_v[1]))

	for fl_p in [
		Vector3(-5.85, Y2F, -0.40),
		Vector3(3.96, Y2F, 0.60),
		Vector3(-2.40, Y2F, -4.60),
		Vector3(1.16, Y2F, -5.96),
	]:
		_emit_floor_lantern(st_2f, st_2f_ember, fl_p)

	H.commit_st(st_2f, "Grand2F_DecorMesh", f2_grp, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(st_2f_brass, "Grand2F_BrassMesh", f2_grp, _brass_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(st_2f_ember, "Grand2F_LanternEmber", f2_grp, _ember_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)

	_attach_wall_decor_to_part(part_nodes, "wall_2f_north", "banner", Vector3(-2.90, Y2F + 2.05, -4.92), 0.0)
	_attach_wall_decor_to_part(part_nodes, "wall_2f_north", "banner", Vector3(0.26, Y2F + 2.05, -4.92), 0.0)
	_attach_wall_decor_to_part(part_nodes, "wall_2f_west", "shield", Vector3(-6.20, Y2F + 2.18, 0.00), 90.0)
	_attach_wall_sconce_to_part(part_nodes, "wall_2f_north", Vector3(3.72, Y2F + 2.15, -4.90), 0.0)
	_attach_wall_sconce_to_part(part_nodes, "wall_2f_west", Vector3(-6.20, Y2F + 2.15, -0.90), 90.0)
	_attach_wall_sconce_to_part(part_nodes, "wall_2f_east", Vector3(6.20, Y2F + 2.15, 0.96), -90.0)
	_attach_wall_sconce_to_part(part_nodes, "wall_2f_south", Vector3(-3.82, Y2F + 2.15, 4.90), 180.0)
	_attach_wall_sconce_to_part(part_nodes, "wall_2f_south", Vector3(3.82, Y2F + 2.15, 4.90), 180.0)

	# 2F Guest Bed Rest Service Point
	var rest_2f_local := Vector3(-2.38, Y2F, -2.55)
	_interactables.append({
		"id": "tavern_2f_bed_rest",
		"kind": "tavern_inn_rest",
		"building_id": BID,
		"floor_idx": 1,
		"name": "客房软床小憩",
		"label": "[E] 在客房小憩（回复全队 HP/MP）",
		"local_pos": rest_2f_local,
		"world_pos": wpos + rot_b * rest_2f_local,
		"radius": 2.15,
		"max_dy": 1.6,
		"cost_gold": 0,
		"enabled": true,
	})

	# 2F Steady Warm Interior Lights
	_add_omni(l2_grp, "Grand2F_WestGuests_Omni", Vector3(-3.40, Y2F + 2.35, 0.0), Color("#FFD596"), 1.85, 8.8, 1.35)
	_add_omni(l2_grp, "Grand2F_Lounge_Omni", Vector3(-0.30, Y2F + 2.30, -2.40), Color("#FFD89C"), 1.75, 8.2, 1.38)
	_add_omni(l2_grp, "Grand2F_Landing_Omni", Vector3(3.60, Y2F + 2.25, -2.10), Color("#FFC978"), 1.70, 7.6, 1.40)
	_add_omni(l2_grp, "Grand2F_BalconyFill_Omni", Vector3(0.40, Y2F + 2.10, 3.20), Color("#FFF3DC"), 1.25, 7.2, 1.42)


# ---------------------------------------------------------------------------
# Sample 1: Morningwind Tavern Interior (legacy b_house_02_r23 fallback)
# ---------------------------------------------------------------------------
func _populate_tavern_interior(
	_root: Node3D,
	wpos: Vector3,
	yaw_deg: float,
	rot_b: Basis,
	f1_grp: Node3D,
	f2_grp: Node3D,
	l1_grp: Node3D,
	l2_grp: Node3D,
	solid_body: StaticBody3D,
	part_nodes: Dictionary
) -> void:
	const Y1F := 0.12
	const Y2F := 3.08
	const BID := "plaza_house_02"

	# 1F Fine Route B Furniture (scale = Vector3.ONE, all aisles >= 1.22m)
	_place_tavern_prop("r22_tav_fireplace", "Tav1F_Fireplace", Vector3(-2.74, Y1F, -1.62), 90.0, f1_grp, solid_body, Vector3(1.10, 2.50, 1.78), wpos, rot_b, yaw_deg)
	_place_tavern_prop("r22_tav_bottle_shelf", "Tav1F_BottleShelf", Vector3(-0.88, Y1F, -2.36), 0.0, f1_grp, solid_body, Vector3(1.76, 2.35, 0.68), wpos, rot_b, yaw_deg)
	_place_tavern_prop("r22_tav_barrel_rack", "Tav1F_BarrelRack", Vector3(1.04, Y1F, -2.24), 0.0, f1_grp, solid_body, Vector3(1.80, 2.00, 0.90), wpos, rot_b, yaw_deg)
	_place_tavern_prop("r22_tav_bar_counter", "Tav1F_BarCounter", Vector3(-0.62, Y1F, -1.02), 0.0, f1_grp, solid_body, Vector3(2.80, 1.48, 1.04), wpos, rot_b, yaw_deg)
	_place_tavern_prop("r22_tav_banquet_table", "Tav1F_BanquetTable", Vector3(-2.18, Y1F, 1.70), 0.0, f1_grp, solid_body, Vector3(2.08, 1.00, 1.60), wpos, rot_b, yaw_deg)

	# 1F Route A Accents: Red-Gold Persian Rug, Welcome Mat, Barstools, Inn Bell/Ledger, Fireplace Embers/Cauldron, Chandelier
	var st_1f := H.begin_st()
	var st_ember := H.begin_st()
	var st_brass := H.begin_st()

	_emit_framed_rug(st_1f, Vector2(-1.65, 1.30), Vector2(3.10, 2.30), Y1F, COL_RUG_RED, COL_RUG_GOLD)
	_emit_framed_rug(st_1f, Vector2(0.0, 2.25), Vector2(1.30, 0.68), Y1F, Color("#613B22"), COL_RUG_GOLD)

	# Hearth logs & warm ember glow inside fireplace mouth (facing +X at X = -2.32, Z = -1.62)
	H._add_box(st_1f, Vector3(0.20, 0.12, 0.48), Vector3(-2.36, Y1F + 0.14, -1.64), 14.0, COL_WALNUT_DARK)
	H._add_box(st_1f, Vector3(0.18, 0.12, 0.44), Vector3(-2.32, Y1F + 0.20, -1.56), -22.0, COL_WALNUT_DARK)
	H._add_box(st_ember, Vector3(0.22, 0.20, 0.34), Vector3(-2.34, Y1F + 0.28, -1.60), 0.0, Color("#FF7A1C"))
	H._add_box(st_ember, Vector3(0.14, 0.28, 0.18), Vector3(-2.32, Y1F + 0.38, -1.60), 0.0, Color("#FFD25A"))
	_spawn_hearth_sparks(f1_grp, "Tav1F_HearthSparks", Vector3(-2.32, Y1F + 0.34, -1.60))

	# Compact simmering iron cauldron next to hearth in SW-side hearth niche (-1.88, Y1F, -0.58 -> wait: leave Z=-0.58 clear of window/door, put at (-2.94, Y1F, -0.45) beside hearth!)
	var pot_c := Vector3(-2.82, Y1F, -0.52)
	H._add_box(st_1f, Vector3(0.56, 0.06, 0.56), pot_c + Vector3(0.0, 0.03, 0.0), 0.0, Color("#5A5B5F"))
	H._add_box(st_1f, Vector3(0.42, 0.28, 0.42), pot_c + Vector3(0.0, 0.22, 0.0), 0.0, COL_IRON)
	H._add_box(st_1f, Vector3(0.32, 0.04, 0.32), pot_c + Vector3(0.0, 0.37, 0.0), 0.0, Color("#D88C28"))
	_add_local_box_collider(solid_body, "Tav1F_CauldronCol", pot_c + Vector3(0.0, 0.22, 0.0), Vector3(0.54, 0.50, 0.54))

	# 2 Wooden Barstools tucked neatly against left-center of bar counter (leaving right end open for Inn Bell/Rest!)
	for sx in [-1.48, -0.78]:
		var sp := Vector3(sx, Y1F, -0.26)
		H._add_box(st_1f, Vector3(0.38, 0.07, 0.38), sp + Vector3(0.0, 0.58, 0.0), 0.0, COL_OAK_WARM)
		H._add_box(st_1f, Vector3(0.30, 0.05, 0.30), sp + Vector3(0.0, 0.22, 0.0), 0.0, COL_WALNUT)
		for lx in [-0.12, 0.12]:
			for lz in [-0.12, 0.12]:
				H._add_box(st_1f, Vector3(0.05, 0.56, 0.05), sp + Vector3(lx, 0.28, lz), 0.0, COL_OAK_DARK)
		_add_local_box_collider(solid_body, "Tav1F_Stool_%.2f" % sx, sp + Vector3(0.0, 0.32, 0.0), Vector3(0.40, 0.64, 0.40))

	# Brass Inn Service Bell, Guest Ledger & Mug on Bar Counter top (at Y1F + 1.00m)
	var bell_p := Vector3(0.52, Y1F + 1.02, -0.62)
	H._add_box(st_brass, Vector3(0.16, 0.10, 0.16), bell_p, 0.0, COL_BRASS)
	H._add_box(st_1f, Vector3(0.34, 0.05, 0.26), bell_p + Vector3(-0.34, -0.02, 0.0), 8.0, Color("#EFE3CA"))
	H._add_box(st_brass, Vector3(0.12, 0.16, 0.12), Vector3(-1.35, Y1F + 1.04, -0.68), 0.0, Color("#C99A3B"))

	# 8-Candle Brass Ring Chandelier attached to Floor_2F ceiling group so 1F cutaway hides it cleanly (zero floating ring / blowout)
	var st_tav_ceil_arch := H.begin_st()
	var st_tav_ceil_brass := H.begin_st()
	var st_tav_ceil_ember := H.begin_st()
	_emit_chandelier(st_tav_ceil_arch, st_tav_ceil_brass, st_tav_ceil_ember, Vector3(-0.45, Y1F + 2.74, 0.15), 0.56)
	H.commit_st(st_tav_ceil_arch, "Tav1F_ChandelierArch", f2_grp, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(st_tav_ceil_brass, "Tav1F_ChandelierBrass", f2_grp, _brass_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(st_tav_ceil_ember, "Tav1F_ChandelierEmber", f2_grp, _ember_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)

	H.commit_st(st_1f, "Tav1F_AccentsMesh", f1_grp, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(st_brass, "Tav1F_BrassMesh", f1_grp, _brass_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(st_ember, "Tav1F_EmbersMesh", f1_grp, _ember_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)

	# Wall-mounted sconces parented to respective cutaway walls so hidden walls hide sconces cleanly
	_attach_wall_sconce_to_part(part_nodes, "wall_1f_north", Vector3(-1.95, Y1F + 1.95, -2.66), 0.0)
	_attach_wall_sconce_to_part(part_nodes, "wall_1f_north", Vector3(0.45, Y1F + 1.95, -2.66), 0.0)
	_attach_wall_sconce_to_part(part_nodes, "wall_1f_west", Vector3(-3.26, Y1F + 1.95, -0.85), 90.0)
	_attach_wall_sconce_to_part(part_nodes, "wall_1f_west", Vector3(-3.26, Y1F + 1.95, 0.85), 90.0)

	# 1F Indoor NPCs (Innkeeper Marta behind bar + Old Sailor Gray near banquet table)
	# Keep Marta's mesh behind bar counter while anchoring her [E] trigger on the front bar edge so it wins cleanly over Gray & Inn Rest.
	var marta_local := Vector3(-0.85, Y1F, -1.78)
	var marta_interact_local := Vector3(-0.65, Y1F, -0.58)
	_spawn_indoor_npc(
		"innkeeper_marta", "旅馆老板娘·玛塔", "innkeeper_marta",
		"villager_04_woman_rose.glb", "res://assets/voxel_r11/chars_vox/npc_villager_f_vox.glb",
		marta_local, 0.0, f1_grp, wpos, rot_b, yaw_deg, BID, 0,
		[
			"欢迎光临晨风酒馆！刚出炉的蜂蜜面包和热炖肉正冒着热气呢。",
			"顺着东边的木梯就能直接走上二楼客房和临街阳台，整栋酒馆里外都是连通的，推门就能上下走动。",
			"要是走累了，随时点一下吧台右侧的旅馆铃铛休息，全队都能瞬间精神满满！"
		],
		marta_interact_local,
		1.90
	)
	var gray_local := Vector3(-1.55, Y1F, 0.50)
	_spawn_indoor_npc(
		"tavern_patron_gray", "老水手·格雷", "tavern_patron",
		"villager_08_diner.glb", "res://assets/voxel_r11/chars_vox/npc_villager_m_vox.glb",
		gray_local, -140.0, f1_grp, wpos, rot_b, yaw_deg, BID, 0,
		[
			"哈哈，这儿的麦酒和西墙壁炉可比 0 米海港的夜风暖和多了！",
			"站在二楼前阳台往下看，整座风铃广场和七孔长桥都能看得一清二楚。"
		],
		null,
		1.60
	)

	# 1F Inn Rest Service Point (right half of bar counter, distinct from Marta & Gray)
	var rest_1f_local := Vector3(0.88, Y1F, -0.42)
	_interactables.append({
		"id": "tavern_inn_rest_1f",
		"kind": "tavern_inn_rest",
		"building_id": BID,
		"floor_idx": 0,
		"name": "晨风旅馆休息",
		"label": "[E] 晨风旅馆休息（回复全队 HP/MP）",
		"local_pos": rest_1f_local,
		"world_pos": wpos + rot_b * rest_1f_local,
		"radius": 1.30,
		"max_dy": 1.6,
		"cost_gold": 0,
		"enabled": true,
	})

	# 1F Warm Lighting (steady soft warm OmniLights, shadow_enabled = false for even illumination without blowout or flicker)
	_add_omni(l1_grp, "Tav1F_ChandelierOmni", Vector3(-0.35, Y1F + 2.28, 0.15), Color("#FFD596"), 1.75, 8.8, 1.40)
	_add_omni(l1_grp, "Tav1F_FireplaceOmni", Vector3(-2.05, Y1F + 1.25, -1.50), Color("#FF9E48"), 1.55, 5.5, 1.50)
	_add_omni(l1_grp, "Tav1F_BarOmni", Vector3(-0.62, Y1F + 1.95, -1.25), Color("#FFC978"), 1.15, 5.5, 1.50)
	_add_omni(l1_grp, "Tav1F_DaylightFillOmni", Vector3(0.0, Y1F + 1.75, 2.05), Color("#FFF2D8"), 1.20, 6.5, 1.45)

	# 2F Guestrooms & Overlook (y = 3.08m, NE landing exit X=1.96, Z in [-2.72,-1.88] strictly clear!)
	_place_tavern_prop("r22_tav_guest_bed", "Tav2F_NW_Bed", Vector3(-2.52, Y2F, -1.66), 0.0, f2_grp, solid_body, Vector3(1.46, 1.20, 1.96), wpos, rot_b, yaw_deg)
	_place_tavern_prop("r22_tav_guest_bed", "Tav2F_SW_Bed", Vector3(-2.26, Y2F, 1.86), 90.0, f2_grp, solid_body, Vector3(1.96, 1.20, 1.46), wpos, rot_b, yaw_deg)
	_place_tavern_prop("r22_tav_nightstand_desk", "Tav2F_Desk", Vector3(-2.82, Y2F, 0.22), 90.0, f2_grp, solid_body, Vector3(0.80, 1.12, 0.90), wpos, rot_b, yaw_deg)
	# Nudged 0.35m W & 0.32m N away from stairwell guardrail/companions while keeping north & central corridors >=1.20m clear
	_place_tavern_prop("r22_tav_wardrobe_chest", "Tav2F_Wardrobe", Vector3(1.07, Y2F, -0.12), -90.0, f2_grp, solid_body, Vector3(0.84, 1.96, 2.10), wpos, rot_b, yaw_deg)

	var st_2f := H.begin_st()
	var st_2f_ember := H.begin_st()
	_emit_framed_rug(st_2f, Vector2(-0.15, 0.35), Vector2(2.00, 2.60), Y2F, COL_RUG_SAGE, COL_RUG_GOLD)
	_emit_framed_rug(st_2f, Vector2(-1.38, -1.55), Vector2(1.00, 1.50), Y2F, COL_RUG_BLUE, COL_RUG_GOLD)
	_emit_potted_plant(st_2f, Vector3(3.04, Y2F, -2.44), 0.88)
	_emit_potted_plant(st_2f, Vector3(1.12, Y2F, 2.38), 0.86)
	_emit_floor_lantern(st_2f, st_2f_ember, Vector3(2.18, Y2F, -2.46))
	H.commit_st(st_2f, "Tav2F_DecorMesh", f2_grp, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(st_2f_ember, "Tav2F_LanternEmber", f2_grp, _ember_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)

	_attach_wall_sconce_to_part(part_nodes, "wall_2f_north", Vector3(-0.30, Y2F + 1.85, -2.66), 0.0)
	_attach_wall_sconce_to_part(part_nodes, "wall_2f_west", Vector3(-3.26, Y2F + 1.85, -0.25), 90.0)

	# 2F Guest Bed Rest Point
	var rest_2f_local := Vector3(-1.55, Y2F, -1.55)
	_interactables.append({
		"id": "tavern_2f_bed_rest",
		"kind": "tavern_inn_rest",
		"building_id": BID,
		"floor_idx": 1,
		"name": "客房软床小憩",
		"label": "[E] 在客房小憩（回复全队 HP/MP）",
		"local_pos": rest_2f_local,
		"world_pos": wpos + rot_b * rest_2f_local,
		"radius": 2.15,
		"max_dy": 1.6,
		"cost_gold": 0,
		"enabled": true,
	})

	# 2F Warm Lighting (3 OmniLights)
	_add_omni(l2_grp, "Tav2F_CenterOmni", Vector3(-0.60, Y2F + 2.05, 0.0), Color("#FFD48E"), 2.1, 8.0, 1.35)
	_add_omni(l2_grp, "Tav2F_LandingOmni", Vector3(2.45, Y2F + 1.95, -2.25), Color("#FFC978"), 1.8, 6.0, 1.45)
	_add_omni(l2_grp, "Tav2F_BalconyDaylightOmni", Vector3(0.0, Y2F + 1.80, 2.05), Color("#FFF2D8"), 1.2, 6.0, 1.45)


# ---------------------------------------------------------------------------
# Sample 2: East Plaza 2F-Balcony House Interior (plaza_house_04 / b_house_04_r23)
# ---------------------------------------------------------------------------
func _populate_house04_interior(
	_root: Node3D,
	wpos: Vector3,
	yaw_deg: float,
	rot_b: Basis,
	f1_grp: Node3D,
	f2_grp: Node3D,
	l1_grp: Node3D,
	l2_grp: Node3D,
	solid_body: StaticBody3D,
	part_nodes: Dictionary
) -> void:
	const Y1F := 0.12
	const Y2F := 3.08
	const BID := "plaza_house_04"

	# 1F Living & Kitchen (inner X in [-3.16, +2.04], Z in [-2.36, +2.20], stair foot (+1.20, -1.78), door (-0.56, +2.20))
	# Fireplace placed flush on windowless East wall (+1.46, 0.12, +0.98) -> leaves >=1.24m to stair & >=2.26m to dining table!
	_place_tavern_prop("r22_tav_fireplace", "H04_1F_Fireplace", Vector3(1.46, Y1F, 0.98), -90.0, f1_grp, solid_body, Vector3(1.10, 2.50, 1.78), wpos, rot_b, yaw_deg)

	var st_1f := H.begin_st()
	var st_1f_ember := H.begin_st()
	var st_1f_brass := H.begin_st()

	# Warm crimson-gold living rug & front doormat
	_emit_framed_rug(st_1f, Vector2(-0.45, 0.40), Vector2(1.90, 1.80), Y1F, COL_RUG_RED, COL_RUG_GOLD)
	_emit_framed_rug(st_1f, Vector2(-0.56, 1.80), Vector2(1.10, 0.56), Y1F, Color("#613B22"), COL_RUG_GOLD)

	# Cozy Oak Cottage Dining Table (1.12 x 0.84) + 2 Oak Stools at (-2.16, Y1F, +0.55) -> >=1.27m clear to door & >=1.33m to stair!
	var tbl_p := Vector3(-2.16, Y1F, 0.55)
	_emit_cottage_dining_set(st_1f, tbl_p, solid_body)

	# Cozy Kitchen Hutch / Pantry & Flour Barrel tucked in NW under-stair nook (-2.68, Y1F, -1.94)
	var hutch_p := Vector3(-2.68, Y1F, -1.94)
	_emit_kitchen_hutch(st_1f, hutch_p, solid_body)

	# Fireplace embers + hearth kettle + sparks
	H._add_box(st_1f, Vector3(0.20, 0.12, 0.44), Vector3(1.06, Y1F + 0.14, 0.98), -18.0, COL_WALNUT_DARK)
	H._add_box(st_1f_ember, Vector3(0.20, 0.20, 0.30), Vector3(1.06, Y1F + 0.28, 0.98), 0.0, Color("#FF7A1C"))
	H._add_box(st_1f_ember, Vector3(0.12, 0.26, 0.16), Vector3(1.04, Y1F + 0.36, 0.98), 0.0, Color("#FFD25A"))
	_spawn_hearth_sparks(f1_grp, "H04_1F_HearthSparks", Vector3(1.06, Y1F + 0.34, 0.98))

	# Warm hanging brass lantern attached to Floor_2F ceiling group so 1F cutaway hides it cleanly
	var st_h04_ceil_arch := H.begin_st()
	var st_h04_ceil_brass := H.begin_st()
	var st_h04_ceil_ember := H.begin_st()
	_emit_hanging_brass_lantern(st_h04_ceil_arch, st_h04_ceil_brass, st_h04_ceil_ember, Vector3(-0.45, Y1F + 2.74, 0.10), 0.44)
	H.commit_st(st_h04_ceil_arch, "H04_1F_CeilingLanternArch", f2_grp, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(st_h04_ceil_brass, "H04_1F_CeilingLanternBrass", f2_grp, _brass_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(st_h04_ceil_ember, "H04_1F_CeilingLanternEmber", f2_grp, _ember_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)

	H.commit_st(st_1f, "H04_1F_DecorMesh", f1_grp, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(st_1f_brass, "H04_1F_BrassMesh", f1_grp, _brass_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(st_1f_ember, "H04_1F_EmbersMesh", f1_grp, _ember_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)

	_attach_wall_sconce_to_part(part_nodes, "wall_1f_east", Vector3(1.98, Y1F + 1.85, -0.35), -90.0)
	_attach_wall_sconce_to_part(part_nodes, "wall_1f_north", Vector3(-0.50, Y1F + 1.85, -2.30), 0.0)

	# 1F Resident Irene NPC
	var irene_local := Vector3(0.15, Y1F, 0.45)
	_spawn_indoor_npc(
		"house04_resident", "居民·艾琳", "house04_resident",
		"villager_02_baker.glb", "res://assets/voxel_r11/chars_vox/npc_villager_f_vox.glb",
		irene_local, -75.0, f1_grp, wpos, rot_b, yaw_deg, BID, 0,
		[
			"啊，欢迎来家里坐坐！外面东侧那条木梯就是我平时晒风干香草和小憩的二楼走廊。",
			"屋里的木楼梯能直接通上二楼卧室，阳台门推开就能望见整个东广场呢。"
		]
	)

	# 1F Warm Lighting (3 steady soft OmniLights)
	_add_omni(l1_grp, "H04_1F_CenterOmni", Vector3(-0.45, Y1F + 2.15, 0.15), Color("#FFD590"), 1.75, 7.5, 1.40)
	_add_omni(l1_grp, "H04_1F_HearthOmni", Vector3(0.85, Y1F + 1.25, 0.95), Color("#FFA84C"), 1.6, 5.0, 1.50)
	_add_omni(l1_grp, "H04_1F_WindowDaylightOmni", Vector3(-1.45, Y1F + 1.65, 1.45), Color("#FFF2D8"), 1.1, 6.0, 1.45)

	# 2F Bedroom & Study (y = 3.08m, NW landing X in [-3.16,-2.24], 2F door at X=-1.76, Z=+2.20 -> straight >=1.74m corridor!)
	_place_tavern_prop("r22_tav_guest_bed", "H04_2F_Bed", Vector3(1.00, Y2F, 1.36), -90.0, f2_grp, solid_body, Vector3(1.96, 1.20, 1.46), wpos, rot_b, yaw_deg)
	_place_tavern_prop("r22_tav_nightstand_desk", "H04_2F_Desk", Vector3(1.52, Y2F, -1.92), 0.0, f2_grp, solid_body, Vector3(0.90, 1.12, 0.80), wpos, rot_b, yaw_deg)

	var st_2f := H.begin_st()
	var st_2f_ember := H.begin_st()
	_emit_framed_rug(st_2f, Vector2(-1.15, 0.40), Vector2(1.60, 2.00), Y2F, COL_RUG_SAGE, COL_RUG_GOLD)
	# Compact carved oak chest + plant against East wall between desk and East window
	H._add_box(st_2f, Vector3(0.48, 0.56, 0.82), Vector3(1.76, Y2F + 0.28, -0.96), 0.0, COL_WALNUT)
	H._add_box(st_2f, Vector3(0.52, 0.08, 0.86), Vector3(1.76, Y2F + 0.58, -0.96), 0.0, COL_OAK_MID)
	_add_local_box_collider(solid_body, "H04_2F_ChestCol", Vector3(1.76, Y2F + 0.32, -0.96), Vector3(0.52, 0.64, 0.86))
	_emit_potted_plant(st_2f, Vector3(0.05, Y2F, 1.88), 0.82)
	_emit_floor_lantern(st_2f, st_2f_ember, Vector3(1.20, Y2F, -1.92))
	H.commit_st(st_2f, "H04_2F_DecorMesh", f2_grp, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(st_2f_ember, "H04_2F_LanternEmber", f2_grp, _ember_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)

	_attach_wall_sconce_to_part(part_nodes, "wall_2f_north", Vector3(1.52, Y2F + 1.85, -2.30), 0.0)
	_attach_wall_sconce_to_part(part_nodes, "wall_2f_east", Vector3(1.98, Y2F + 1.85, 1.36), -90.0)

	# 2F Warm Lighting (3 OmniLights)
	_add_omni(l2_grp, "H04_2F_CenterOmni", Vector3(-0.60, Y2F + 2.00, 0.20), Color("#FFD590"), 2.2, 7.5, 1.35)
	_add_omni(l2_grp, "H04_2F_BedsideOmni", Vector3(1.15, Y2F + 1.65, 1.10), Color("#FFC978"), 1.5, 5.0, 1.45)
	_add_omni(l2_grp, "H04_2F_DaylightOmni", Vector3(-1.45, Y2F + 1.75, 1.50), Color("#FFF2D8"), 1.1, 6.0, 1.45)


# ---------------------------------------------------------------------------
# Furniture Placement, UV Cleaning, NPC Spawning & Geometry Helpers
# ---------------------------------------------------------------------------
func _place_tavern_prop(
	prop_id: String,
	node_name: String,
	target_local_pos: Vector3,
	yaw_deg: float,
	parent: Node3D,
	solid_body: StaticBody3D,
	fallback_col_sz: Vector3,
	bld_wpos: Vector3,
	bld_rot_b: Basis,
	bld_yaw_deg: float
) -> Node3D:
	var glb_path := str(TAVERN_PROP_FILES.get(prop_id, ""))
	var inst := H.load_glb_node(glb_path)
	if inst == null:
		push_warning("[R24SeamlessBuildingsBuilder] Missing tavern prop GLB: %s" % glb_path)
		asset_load_status[node_name] = {"id": prop_id, "path": glb_path, "loaded": false, "scale": [1.0, 1.0, 1.0]}
		if solid_body != null:
			_add_local_box_collider(solid_body, node_name + "_Col", target_local_pos + Vector3(0.0, fallback_col_sz.y * 0.5, 0.0), fallback_col_sz, yaw_deg)
		return null

	inst.name = node_name
	inst.scale = Vector3.ONE
	inst.rotation_degrees.y = yaw_deg
	parent.add_child(inst)
	H.prepare_route_b_instance(inst)
	_clean_tavern_prop_uv_and_materials(inst, prop_id)
	H.set_gi_mode_recursive(inst, GeometryInstance3D.GI_MODE_STATIC)

	var aabb := H.compute_node_aabb(inst)
	var center_off := Vector3(aabb.position.x + aabb.size.x * 0.5, aabb.position.y, aabb.position.z + aabb.size.z * 0.5)
	var rot_p := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	inst.position = target_local_pos - rot_p * center_off

	if prop_id == "r22_tav_wardrobe_chest" and aabb.size.x > 0.1 and aabb.size.y > 0.1:
		var st_cap := H.begin_st()
		var cap_c := Vector3(aabb.position.x + aabb.size.x * 0.5, aabb.position.y + aabb.size.y + 0.014, aabb.position.z + aabb.size.z * 0.5)
		H._add_box(st_cap, Vector3(aabb.size.x + 0.04, 0.042, aabb.size.z + 0.04), cap_c, 0.0, COL_WALNUT)
		H._add_box(st_cap, Vector3(aabb.size.x - 0.08, 0.024, aabb.size.z - 0.08), cap_c + Vector3(0.0, 0.022, 0.0), 0.0, COL_WALNUT_DARK)
		H.commit_st(st_cap, node_name + "_WalnutTopCap", inst, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)

	var col_sz := Vector3(
		maxf(0.32, aabb.size.x * 0.90) if aabb.size.x > 0.1 else fallback_col_sz.x,
		maxf(0.45, aabb.size.y) if aabb.size.y > 0.1 else fallback_col_sz.y,
		maxf(0.32, aabb.size.z * 0.90) if aabb.size.z > 0.1 else fallback_col_sz.z
	)
	if solid_body != null:
		_add_local_box_collider(solid_body, node_name + "_Col", target_local_pos + Vector3(0.0, col_sz.y * 0.5, 0.0), col_sz, yaw_deg)

	asset_load_status[node_name] = {
		"id": prop_id,
		"path": glb_path,
		"loaded": true,
		"scale": [1.0, 1.0, 1.0],
	}
	audit_items.append({
		"id": "furn_" + node_name,
		"category": "interior_furniture",
		"tier": "+24m",
		"pos": bld_wpos + bld_rot_b * target_local_pos,
		"size": Vector3(col_sz.x, col_sz.y, col_sz.z),
		"yaw": bld_yaw_deg + yaw_deg,
		"sample_mode": "center",
		"allow_water": false,
	})
	return inst


func _clean_tavern_prop_uv_and_materials(root: Node3D, prop_id: String) -> void:
	var is_fireplace := (prop_id == "r22_tav_fireplace")
	var is_bed := (prop_id == "r22_tav_guest_bed")
	var wood_remap := {
		9: 28, 10: 27, 11: 26, 16: 28, 31: 26, 32: 27, 33: 28,
	}
	var chimney_stone_remap := {
		9: 22, 10: 21, 11: 20, 16: 22, 31: 21, 32: 22, 33: 23,
	}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				var src_mesh := mi.mesh
				var dst_mesh := ArrayMesh.new()
				for si in range(src_mesh.get_surface_count()):
					var arrays := src_mesh.surface_get_arrays(si)
					var mats: Material = mi.get_active_material(si)
					if arrays.size() > Mesh.ARRAY_TEX_UV and arrays[Mesh.ARRAY_TEX_UV] != null and arrays[Mesh.ARRAY_VERTEX] != null:
						var verts := arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
						var uvs := (arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array).duplicate()
						for vi in range(uvs.size()):
							var uv := uvs[vi]
							var col_i := clampi(int(uv.x * 8.0), 0, 7)
							var row_i := clampi(int(uv.y * 8.0), 0, 7)
							var pidx := row_i * 8 + col_i
							var vpos := verts[vi]
							var new_idx := pidx
							if is_fireplace and vpos.y > 1.32:
								if chimney_stone_remap.has(pidx):
									new_idx = int(chimney_stone_remap[pidx])
							elif is_bed and pidx == 34:
								if not (vpos.y > 0.36 and absf(vpos.x) < 0.56 and absf(vpos.z) < 0.80):
									new_idx = 28
							elif wood_remap.has(pidx):
								new_idx = int(wood_remap[pidx])
							elif not is_bed and pidx == 34:
								new_idx = 28
							if new_idx != pidx:
								var n_col := new_idx % 8
								var n_row := new_idx / 8
								uvs[vi] = Vector2((float(n_col) + 0.5) / 8.0, (float(n_row) + 0.5) / 8.0)
						arrays[Mesh.ARRAY_TEX_UV] = uvs
					dst_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
					if mats is StandardMaterial3D:
						var sm := (mats as StandardMaterial3D).duplicate() as StandardMaterial3D
						sm.albedo_color = Color(0.98, 0.99, 1.00, 1.0)
						sm.vertex_color_is_srgb = false
						sm.roughness = 0.92
						sm.metallic = 0.0
						sm.metallic_specular = 0.08
						sm.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
						sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
						dst_mesh.surface_set_material(si, sm)
				mi.mesh = dst_mesh
				for si in range(dst_mesh.get_surface_count()):
					mi.set_surface_override_material(si, dst_mesh.surface_get_material(si))
		for ch in cur.get_children():
			stack.append(ch)


func _spawn_indoor_npc(
	npc_id: String,
	npc_name: String,
	portrait_id: String,
	chibi_filename: String,
	fallback_path: String,
	local_pos: Vector3,
	facing_deg: float,
	parent: Node3D,
	bld_wpos: Vector3,
	bld_rot_b: Basis,
	bld_yaw_deg: float,
	bid: String,
	floor_idx: int,
	lines: Array[String],
	interact_local_override: Variant = null,
	interact_radius: float = 2.20
) -> void:
	var glb_path := VILLAGER_CHIBI_DIR.path_join(chibi_filename)
	var vis := H.load_glb_node(glb_path)
	if vis == null and not fallback_path.is_empty():
		glb_path = fallback_path
		vis = H.load_glb_node(glb_path)

	var npc_root := Node3D.new()
	npc_root.name = "IndoorNPC_%s" % npc_id
	npc_root.position = local_pos
	npc_root.rotation_degrees.y = facing_deg
	parent.add_child(npc_root)

	var rig: VoxelProceduralRig = null
	if vis != null:
		vis.name = "Visual"
		npc_root.add_child(vis)
		VoxelTownBuilderScript.apply_voxel_material_standards(vis, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		var ab := H.compute_node_aabb(vis)
		if ab.size.y > 0.1:
			var sc := 1.46 / ab.size.y
			vis.scale = Vector3.ONE * sc
			vis.position.y = -ab.position.y * sc
		rig = VoxelProceduralRigScript.new()
		rig.name = "IndoorNPCRig"
		vis.add_child(rig)
		if not rig.setup(vis, {}):
			rig.queue_free()
			rig = null

	var sb := StaticBody3D.new()
	sb.name = "IndoorNPCCol_%s" % npc_id
	sb.collision_layer = LAYER_NPC
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.30
	cyl.height = 1.46
	cs.shape = cyl
	cs.position = Vector3(0.0, 0.73, 0.0)
	sb.add_child(cs)
	npc_root.add_child(sb)

	var world_pos := bld_wpos + bld_rot_b * local_pos
	var inter_local := local_pos
	if interact_local_override is Vector3:
		inter_local = interact_local_override as Vector3
	var inter_world := bld_wpos + bld_rot_b * inter_local
	_indoor_npcs.append({
		"id": npc_id,
		"name": npc_name,
		"portrait_id": portrait_id,
		"building_id": bid,
		"floor_idx": floor_idx,
		"local_pos": local_pos,
		"world_pos": world_pos,
		"facing_deg": facing_deg,
		"node": npc_root,
		"rig": rig,
	})
	_interactables.append({
		"id": npc_id,
		"kind": "indoor_npc",
		"building_id": bid,
		"floor_idx": floor_idx,
		"name": npc_name,
		"portrait_id": portrait_id,
		"label": "[E] 与 %s 对话" % npc_name,
		"local_pos": inter_local,
		"world_pos": inter_world,
		"radius": interact_radius,
		"max_dy": 1.6,
		"lines": lines,
		"line": lines[0] if not lines.is_empty() else "",
		"enabled": true,
	})
	audit_items.append({
		"id": "indoor_npc_" + npc_id,
		"category": "npc",
		"tier": "+24m",
		"pos": world_pos,
		"size": Vector3(0.6, 1.46, 0.6),
		"yaw": bld_yaw_deg + facing_deg,
		"sample_mode": "center",
		"allow_water": false,
	})


func _init_materials() -> void:
	_proc_mat = VoxelTownBuilderScript.get_shared_procedural_vc_material()

	_glass_mat = StandardMaterial3D.new()
	_glass_mat.albedo_color = Color("#F5DFAD")
	_glass_mat.emission_enabled = true
	_glass_mat.emission = Color("#E8BA62")
	_glass_mat.emission_energy_multiplier = 0.65
	_glass_mat.roughness = 0.36

	_ember_mat = StandardMaterial3D.new()
	_ember_mat.vertex_color_use_as_albedo = true
	_ember_mat.vertex_color_is_srgb = false
	_ember_mat.emission_enabled = true
	_ember_mat.emission = Color("#FFAA38")
	_ember_mat.emission_energy_multiplier = 2.25
	_ember_mat.roughness = 0.32

	_brass_mat = StandardMaterial3D.new()
	_brass_mat.vertex_color_use_as_albedo = true
	_brass_mat.vertex_color_is_srgb = false
	_brass_mat.metallic = 0.72
	_brass_mat.roughness = 0.28
	_brass_mat.emission_enabled = true
	_brass_mat.emission = Color("#8C6422")
	_brass_mat.emission_energy_multiplier = 0.14


func _add_omni(parent: Node3D, lname: String, pos: Vector3, col: Color, energy: float, range_m: float, atten: float) -> OmniLight3D:
	var lt := OmniLight3D.new()
	lt.name = lname
	lt.position = pos
	lt.light_color = col
	lt.light_energy = energy
	lt.omni_range = range_m
	lt.omni_attenuation = atten
	lt.shadow_enabled = false
	lt.distance_fade_enabled = true
	lt.distance_fade_begin = 26.0
	lt.distance_fade_length = 10.0
	parent.add_child(lt)
	return lt


func _spawn_hearth_sparks(parent: Node3D, sname: String, pos: Vector3) -> void:
	var sparks := CPUParticles3D.new()
	sparks.name = sname
	sparks.position = pos
	sparks.amount = 5
	sparks.lifetime = 0.65
	sparks.preprocess = 0.4
	var smesh := BoxMesh.new()
	smesh.size = Vector3(0.022, 0.022, 0.022)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.vertex_color_use_as_albedo = true
	smat.emission_enabled = true
	smat.emission = Color("#FFB240")
	smat.emission_energy_multiplier = 1.2
	smesh.material = smat
	sparks.mesh = smesh
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = 0.08
	sparks.direction = Vector3(0.0, 1.0, 0.0)
	sparks.spread = 15.0
	sparks.gravity = Vector3(0.0, -1.6, 0.0)
	sparks.initial_velocity_min = 0.35
	sparks.initial_velocity_max = 0.65
	parent.add_child(sparks)


func _attach_wall_sconce_to_part(part_nodes: Dictionary, wall_key: String, pos: Vector3, yaw_deg: float) -> void:
	if not part_nodes.has(wall_key):
		return
	var wall_node := part_nodes[wall_key] as Node3D
	if wall_node == null or not is_instance_valid(wall_node):
		return
	var st_arch := H.begin_st()
	var st_glass := H.begin_st()
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	H._add_box_basis(st_arch, Vector3(0.08, 0.22, 0.10), pos - b * Vector3(0.0, 0.0, 0.05), b, COL_IRON)
	H._add_box_basis(st_arch, Vector3(0.16, 0.05, 0.16), pos + b * Vector3(0.0, 0.14, 0.08), b, COL_IRON)
	H._add_box_basis(st_glass, Vector3(0.13, 0.18, 0.13), pos + b * Vector3(0.0, 0.02, 0.08), b, Color("#FFCA64"))
	H.commit_st(st_arch, "SconceFrame", wall_node, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(st_glass, "SconceGlow", wall_node, _glass_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)
	_add_omni(wall_node, "SconceOmni_%s_%.2f_%.2f" % [wall_key, pos.x, pos.z], pos + b * Vector3(0.0, 0.04, 0.24), Color("#FFD288"), 0.55, 3.8, 1.55)


func _attach_wall_decor_to_part(part_nodes: Dictionary, wall_key: String, kind: String, pos: Vector3, yaw_deg: float) -> void:
	if not part_nodes.has(wall_key):
		return
	var wall_node := part_nodes[wall_key] as Node3D
	if wall_node == null or not is_instance_valid(wall_node):
		return
	var st_d := H.begin_st()
	var st_b := H.begin_st()
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	if kind == "shield":
		# Heraldic oak heater shield with brass boss & crossed walnut trim
		H._add_box_basis(st_d, Vector3(0.56, 0.68, 0.06), pos + b * Vector3(0.0, 0.0, 0.02), b, COL_WALNUT_DARK)
		H._add_box_basis(st_d, Vector3(0.44, 0.54, 0.05), pos + b * Vector3(0.0, 0.0, 0.04), b, COL_RUG_RED)
		H._add_box_basis(st_b, Vector3(0.14, 0.14, 0.06), pos + b * Vector3(0.0, 0.04, 0.06), b, COL_BRASS)
	elif kind == "banner":
		# Narrow warm crimson & gold woven wall tapestry (fits on wall piers between windows!)
		H._add_box_basis(st_d, Vector3(0.42, 0.05, 0.05), pos + b * Vector3(0.0, 0.44, 0.02), b, COL_WALNUT)
		H._add_box_basis(st_d, Vector3(0.32, 0.78, 0.03), pos + b * Vector3(0.0, 0.04, 0.03), b, COL_RUG_RED)
		H._add_box_basis(st_b, Vector3(0.18, 0.18, 0.04), pos + b * Vector3(0.0, 0.12, 0.04), b, COL_RUG_GOLD)
	elif kind == "shelf":
		# Wooden back-bar wall shelf with pewter tankards & glazed ceramic jugs
		H._add_box_basis(st_d, Vector3(1.16, 0.06, 0.24), pos + b * Vector3(0.0, 0.0, 0.10), b, COL_WALNUT)
		H._add_box_basis(st_d, Vector3(0.08, 0.18, 0.20), pos + b * Vector3(-0.44, -0.10, 0.08), b, COL_WALNUT_DARK)
		H._add_box_basis(st_d, Vector3(0.08, 0.18, 0.20), pos + b * Vector3(0.44, -0.10, 0.08), b, COL_WALNUT_DARK)
		for mx in [-0.36, -0.12, 0.14, 0.38]:
			H._add_box_basis(st_b, Vector3(0.10, 0.16, 0.10), pos + b * Vector3(mx, 0.11, 0.11), b, COL_BRASS if mx < 0.0 else Color("#C8A878"))
	H.commit_st(st_d, "WallDecor_%s_%s" % [kind, wall_key], wall_node, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(st_b, "WallDecorTrim_%s_%s" % [kind, wall_key], wall_node, _brass_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_STATIC)


func _emit_cottage_dining_set(st: SurfaceTool, tbl_p: Vector3, solid_body: StaticBody3D) -> void:
	# Compact 1.12m x 0.84m oak table + 2 tucked oak stools + ceramic soup pot & bread loaf
	H._add_box(st, Vector3(1.12, 0.08, 0.84), tbl_p + Vector3(0.0, 0.72, 0.0), 0.0, COL_OAK_WARM)
	for lx in [-0.46, 0.46]:
		for lz in [-0.32, 0.32]:
			H._add_box(st, Vector3(0.09, 0.70, 0.09), tbl_p + Vector3(lx, 0.35, lz), 0.0, COL_OAK_DARK)
	H._add_box(st, Vector3(0.56, 0.02, 0.56), tbl_p + Vector3(0.0, 0.77, 0.0), 0.0, Color("#F2E5C6"))
	H._add_box(st, Vector3(0.24, 0.14, 0.24), tbl_p + Vector3(-0.14, 0.84, 0.0), 12.0, COL_IRON)
	H._add_box(st, Vector3(0.22, 0.10, 0.16), tbl_p + Vector3(0.20, 0.82, -0.08), -15.0, Color("#D69E52"))
	for sz_off in [-0.48, 0.48]:
		var sp := tbl_p + Vector3(0.0, 0.0, sz_off)
		H._add_box(st, Vector3(0.36, 0.06, 0.36), sp + Vector3(0.0, 0.44, 0.0), 0.0, COL_OAK_MID)
		for lx in [-0.12, 0.12]:
			for lz in [-0.12, 0.12]:
				H._add_box(st, Vector3(0.05, 0.42, 0.05), sp + Vector3(lx, 0.21, lz), 0.0, COL_WALNUT_DARK)
	_add_local_box_collider(solid_body, "H04_1F_DiningTableCol", tbl_p + Vector3(0.0, 0.45, 0.0), Vector3(1.12, 0.90, 1.18))


func _emit_kitchen_hutch(st: SurfaceTool, hp: Vector3, solid_body: StaticBody3D) -> void:
	H._add_box(st, Vector3(0.84, 0.78, 0.54), hp + Vector3(0.0, 0.39, 0.0), 0.0, COL_OAK_MID)
	H._add_box(st, Vector3(0.88, 0.06, 0.58), hp + Vector3(0.0, 0.80, 0.0), 0.0, COL_WALNUT)
	H._add_box(st, Vector3(0.82, 0.88, 0.34), hp + Vector3(0.0, 1.26, -0.10), 0.0, COL_OAK_DARK)
	H._add_box(st, Vector3(0.20, 0.24, 0.20), hp + Vector3(-0.20, 0.96, 0.06), 0.0, Color("#D8C6A2"))
	H._add_box(st, Vector3(0.18, 0.22, 0.18), hp + Vector3(0.18, 0.95, 0.06), 0.0, Color("#B85838"))
	_add_local_box_collider(solid_body, "H04_1F_HutchCol", hp + Vector3(0.0, 0.85, 0.0), Vector3(0.88, 1.70, 0.58))


func _emit_framed_rug(st: SurfaceTool, center_xz: Vector2, sz: Vector2, y_floor: float, fill_col: Color, border_col: Color) -> void:
	var bw := 0.14
	var ry := y_floor + 0.014
	var cx := center_xz.x
	var cz := center_xz.y
	var iw := maxf(0.20, sz.x - bw * 2.0)
	var id := maxf(0.20, sz.y - bw * 2.0)
	H._add_box(st, Vector3(sz.x, 0.024, bw), Vector3(cx, ry, cz - sz.y * 0.5 + bw * 0.5), 0.0, border_col)
	H._add_box(st, Vector3(sz.x, 0.024, bw), Vector3(cx, ry, cz + sz.y * 0.5 - bw * 0.5), 0.0, border_col)
	H._add_box(st, Vector3(bw, 0.024, id), Vector3(cx - sz.x * 0.5 + bw * 0.5, ry, cz), 0.0, border_col)
	H._add_box(st, Vector3(bw, 0.024, id), Vector3(cx + sz.x * 0.5 - bw * 0.5, ry, cz), 0.0, border_col)
	H._add_box(st, Vector3(iw, 0.012, id), Vector3(cx, y_floor + 0.008, cz), 0.0, fill_col)


func _emit_chandelier(st_arch: SurfaceTool, st_brass: SurfaceTool, st_ember: SurfaceTool, hang_top: Vector3, rad: float) -> void:
	var ring_y := hang_top.y - 0.42
	var col_brass_warm := Color("#E2B857")
	var col_brass_trim := Color("#C99A3B")
	H._add_box(st_brass, Vector3(0.08, 0.42, 0.08), Vector3(hang_top.x, (hang_top.y + ring_y) * 0.5, hang_top.z), 0.0, col_brass_trim)
	H._add_box(st_brass, Vector3(0.22, 0.08, 0.22), hang_top, 0.0, col_brass_warm)
	H._add_box(st_brass, Vector3(0.18, 0.12, 0.18), Vector3(hang_top.x, ring_y, hang_top.z), 0.0, col_brass_warm)
	var segs := 8
	for i in range(segs):
		var a0 := float(i) / float(segs) * TAU
		var a1 := float(i + 1) / float(segs) * TAU
		var am := (a0 + a1) * 0.5
		var p0 := Vector3(hang_top.x + cos(a0) * rad, ring_y, hang_top.z + sin(a0) * rad)
		var p1 := Vector3(hang_top.x + cos(a1) * rad, ring_y, hang_top.z + sin(a1) * rad)
		var yaw_s := rad_to_deg(atan2(-(p1.z - p0.z), p1.x - p0.x))
		H._add_box(st_brass, Vector3((p1 - p0).length() + 0.04, 0.08, 0.07), (p0 + p1) * 0.5, yaw_s, col_brass_warm)
		if i % 2 == 0:
			var arm_mid := Vector3(hang_top.x + cos(a0) * (rad * 0.5), ring_y, hang_top.z + sin(a0) * (rad * 0.5))
			H._add_box(st_brass, Vector3(rad, 0.05, 0.05), arm_mid, rad_to_deg(-a0), col_brass_trim)
		var cp := Vector3(hang_top.x + cos(am) * (rad + 0.04), ring_y + 0.05, hang_top.z + sin(am) * (rad + 0.04))
		H._add_box(st_brass, Vector3(0.10, 0.05, 0.10), cp, 0.0, col_brass_warm)
		H._add_box(st_arch, Vector3(0.06, 0.12, 0.06), cp + Vector3(0.0, 0.08, 0.0), 0.0, Color("#FAF0DA"))
		H._add_box(st_ember, Vector3(0.05, 0.08, 0.05), cp + Vector3(0.0, 0.18, 0.0), 0.0, Color("#FFE89E"))


func _emit_hanging_brass_lantern(st_arch: SurfaceTool, st_brass: SurfaceTool, st_ember: SurfaceTool, hang_pos: Vector3, drop_len: float) -> void:
	var lc := hang_pos - Vector3(0.0, drop_len, 0.0)
	H._add_box(st_arch, Vector3(0.05, drop_len, 0.05), hang_pos - Vector3(0.0, drop_len * 0.5, 0.0), 0.0, COL_IRON)
	H._add_box(st_brass, Vector3(0.24, 0.06, 0.24), lc + Vector3(0.0, 0.14, 0.0), 0.0, COL_BRASS)
	H._add_box(st_brass, Vector3(0.20, 0.05, 0.20), lc - Vector3(0.0, 0.14, 0.0), 0.0, COL_BRASS)
	H._add_box(st_ember, Vector3(0.16, 0.20, 0.16), lc, 0.0, Color("#FFE28A"))


func _emit_floor_lantern(st_arch: SurfaceTool, st_ember: SurfaceTool, pos: Vector3) -> void:
	H._add_box(st_arch, Vector3(0.26, 0.07, 0.26), pos + Vector3(0.0, 0.035, 0.0), 0.0, COL_OAK_DARK)
	H._add_box(st_arch, Vector3(0.22, 0.05, 0.22), pos + Vector3(0.0, 0.34, 0.0), 0.0, COL_IRON)
	H._add_box(st_ember, Vector3(0.18, 0.22, 0.18), pos + Vector3(0.0, 0.18, 0.0), 0.0, Color("#FFBE48"))


func _emit_potted_plant(st: SurfaceTool, pos: Vector3, sc: float) -> void:
	H._add_box(st, Vector3(0.32 * sc, 0.24 * sc, 0.32 * sc), pos + Vector3(0.0, 0.12 * sc, 0.0), 0.0, Color("#A45632"))
	H._add_box(st, Vector3(0.38 * sc, 0.06 * sc, 0.38 * sc), pos + Vector3(0.0, 0.26 * sc, 0.0), 0.0, Color("#BD693E"))
	H._add_box(st, Vector3(0.06 * sc, 0.48 * sc, 0.06 * sc), pos + Vector3(0.0, 0.50 * sc, 0.0), 0.0, COL_OAK_MID)
	for lc in [
		[0.0, 0.44, 0.0, 0.26, 0.12, 0.26, 12.0, "#2F5829"],
		[-0.12, 0.56, 0.09, 0.18, 0.12, 0.16, 26.0, "#3F7A38"],
		[0.12, 0.58, -0.08, 0.18, 0.12, 0.16, -22.0, "#4E8D3F"],
		[0.0, 0.72, 0.0, 0.22, 0.16, 0.22, 18.0, "#589A46"],
	]:
		H._add_box(st, Vector3(float(lc[3]) * sc, float(lc[4]) * sc, float(lc[5]) * sc), pos + Vector3(float(lc[0]) * sc, float(lc[1]) * sc, float(lc[2]) * sc), float(lc[6]), Color(str(lc[7])))


# ---------------------------------------------------------------------------
# Physics Shape Helpers (Local Coordinate Space)
# ---------------------------------------------------------------------------
func _add_local_box_collider(body: StaticBody3D, cname: String, pos: Vector3, size: Vector3, yaw_deg: float = 0.0) -> void:
	var cs := CollisionShape3D.new()
	cs.name = cname
	var bx := BoxShape3D.new()
	bx.size = size
	cs.shape = bx
	cs.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), pos)
	body.add_child(cs)


func _add_smooth_ramp_prism(body: StaticBody3D, rid: String, p0: Vector3, p1: Vector3, width_m: float, p0_lip: float, p1_lip: float) -> void:
	var dir_xz := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z)
	var horiz_len := dir_xz.length()
	if horiz_len < 0.05:
		return
	var fwd := dir_xz / horiz_len
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	var hw := width_m * 0.5
	var soffit_depth := 0.38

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

	var lip_h := 0.36
	var yaw := rad_to_deg(atan2(-fwd.z, fwd.x))
	var b_flat := Basis(Vector3.UP, deg_to_rad(yaw))
	if p0_lip > 0.01:
		var lip0_c := p0 - fwd * (p0_lip * 0.5) + Vector3(0.0, -lip_h * 0.5, 0.0)
		var cs0 := CollisionShape3D.new()
		cs0.name = "%s_LipP0" % rid
		var bx0 := BoxShape3D.new()
		bx0.size = Vector3(p0_lip + 0.04, lip_h, width_m)
		cs0.shape = bx0
		cs0.transform = Transform3D(b_flat, lip0_c)
		body.add_child(cs0)
	if p1_lip > 0.01:
		var lip1_c := p1 + fwd * (p1_lip * 0.5) + Vector3(0.0, -lip_h * 0.5, 0.0)
		var cs1 := CollisionShape3D.new()
		cs1.name = "%s_LipP1" % rid
		var bx1 := BoxShape3D.new()
		bx1.size = Vector3(p1_lip + 0.04, lip_h, width_m)
		cs1.shape = bx1
		cs1.transform = Transform3D(b_flat, lip1_c)
		body.add_child(cs1)


func _add_sloped_stair_rail(body: StaticBody3D, rid: String, p0: Vector3, p1: Vector3, half_off: float, side_sgn: float) -> void:
	# Guard only the elevated upper portion (t in [0.30, 0.96]) so party can turn cleanly at the stair foot without snagging
	var q0 := p0.lerp(p1, 0.30)
	var q1 := p0.lerp(p1, 0.96)
	var dir_xz := Vector3(q1.x - q0.x, 0.0, q1.z - q0.z)
	var horiz_len := dir_xz.length()
	if horiz_len < 0.05:
		return
	var fwd := dir_xz / horiz_len
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	var dy := q1.y - q0.y
	var yaw := rad_to_deg(atan2(-fwd.z, fwd.x))
	var slope := atan2(dy, horiz_len)
	var raw_len := maxf(0.20, sqrt(horiz_len * horiz_len + dy * dy))
	var ramp_basis := Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.FORWARD, -slope)
	var rmid := ((q0 + q1) * 0.5) + right * (half_off * side_sgn) + Vector3(0.0, 0.85, 0.0)
	var cs := CollisionShape3D.new()
	cs.name = rid
	var bx := BoxShape3D.new()
	bx.size = Vector3(raw_len, 1.35, 0.12)
	cs.shape = bx
	cs.transform = Transform3D(ramp_basis, rmid)
	body.add_child(cs)


static func _arr_to_v3(a: Array) -> Vector3:
	if a.size() < 3:
		return Vector3.ZERO
	return Vector3(float(a[0]), float(a[1]), float(a[2]))
