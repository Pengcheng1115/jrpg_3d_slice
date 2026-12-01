extends Node3D
class_name R24CollisionBuilder

## Round 21 Stage C5 Collision System Builder (Task B Upgraded).
## Collision Layers:
##   1  (bit 0) = Merged coplanar walkable decks, bridges, per-step stair treads & elevator car
##   2  (bit 1) = Solid buildings (true wall segments + rounded outer corners + concave diverters),
##                cliff rock, props & slim awning cylinder posts (r <= 0.14m)
##   4  (bit 2) = NPC capsules
##   8  (bit 3) = Player Aren capsule
##   16 (bit 4) = Companion follower capsules
##   32 (bit 5) = Cliff, quay, bridge, continuous stair guardrails, flared mouths & L-corner diverters
##   64 (bit 6) = River/harbor water audit sheet (used only by audit_floating water checks)

const LAYER_WALKABLE := 1
const LAYER_SOLID := 2
const LAYER_NPC := 4
const LAYER_PLAYER := 8
const LAYER_COMPANION := 16
const LAYER_GUARDRAIL := 32
const LAYER_WATER := 64
const LAYER_CAMERA_WALL := 128

const OUTER_CORNER_RADIUS_M := 0.21
const CONCAVE_BEVEL_LEG_M := 0.48

var registered_solid_entities: Array[Dictionary] = []
var registered_occluders: Array[Dictionary] = []

var _walkable_body: StaticBody3D = null
var _stair_ramps_body: StaticBody3D = null
var _solid_body: StaticBody3D = null
var _props_body: StaticBody3D = null
var _guardrail_body: StaticBody3D = null
var _buildings_body: StaticBody3D = null
var _camera_blockers_body: StaticBody3D = null
var _water_audit_body: StaticBody3D = null

var _summary_stats: Dictionary = {}
var _exported_specs: Dictionary = {}


func build_all_collisions(
	plaza_builder: R24PlazaAndHorizonBuilder,
	mid_builder: R24MidCliffBuilder,
	harbor_builder: R24HarborLowerBuilder,
	links_builder: R24SummitAndLinksBuilder,
	wall_footprints: Dictionary
) -> Dictionary:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()

	registered_solid_entities.clear()
	registered_occluders.clear()
	_exported_specs.clear()

	_walkable_body = _make_static_body("WalkableDecksAndRampsBody", LAYER_WALKABLE | LAYER_CAMERA_WALL)
	_stair_ramps_body = _make_static_body("WalkableStairStepsBody", LAYER_WALKABLE)
	_solid_body = _make_static_body("SolidTerrainAndFoundationsBody", LAYER_SOLID | LAYER_CAMERA_WALL)
	_props_body = _make_static_body("SolidPropsBody", LAYER_SOLID)
	_guardrail_body = _make_static_body("SafetyGuardrailsBody", LAYER_GUARDRAIL)
	_buildings_body = _make_static_body("BuildingWallFootprintsBody", LAYER_SOLID | LAYER_CAMERA_WALL)
	_camera_blockers_body = _make_static_body("BuildingCameraBlockersBody", LAYER_CAMERA_WALL)
	_water_audit_body = _make_static_body("WaterAuditSurfaceBody", LAYER_WATER)

	var all_walkables: Array[Dictionary] = []
	var all_guardrails: Array[Dictionary] = []
	var all_solids: Array[Dictionary] = []
	var all_props: Array[Dictionary] = []
	var all_buildings: Array[Dictionary] = []
	var all_waters: Array[Dictionary] = []
	var all_stairs_meta: Array[Dictionary] = []

	for b in [plaza_builder, mid_builder, harbor_builder, links_builder]:
		if b == null:
			continue
		if "walkable_box_specs" in b:
			for s in (b.walkable_box_specs as Array):
				all_walkables.append(s as Dictionary)
		if "guardrail_box_specs" in b:
			for g in (b.guardrail_box_specs as Array):
				all_guardrails.append(g as Dictionary)
		if "solid_box_specs" in b:
			for sd in (b.solid_box_specs as Array):
				all_solids.append(sd as Dictionary)
		if "prop_collider_specs" in b:
			for pr in (b.prop_collider_specs as Array):
				all_props.append(pr as Dictionary)
		if "building_records" in b:
			for br in (b.building_records as Array):
				all_buildings.append(br as Dictionary)
		if "water_audit_specs" in b:
			for wt in (b.water_audit_specs as Array):
				all_waters.append(wt as Dictionary)
		if "stair_bounds_for_blades" in b:
			for sb in (b.stair_bounds_for_blades as Array):
				var sbd := sb as Dictionary
				if sbd.has("p0") and sbd.has("p1") and not str(sbd.get("id", "")).begins_with("Tower") and not str(sbd.get("id", "")).begins_with("Summit"):
					all_stairs_meta.append(sbd)

	# 1. Merge coplanar horizontal walkable decks while keeping sloped bridges & per-step stair boxes exact
	var merge_res := _merge_coplanar_walkables(all_walkables)
	var merged_decks := merge_res["merged_decks"] as Array[Dictionary]
	var passthrough_walkables := merge_res["passthrough"] as Array[Dictionary]
	var stair_steps := merge_res["stair_steps"] as Array[Dictionary]

	var w_deck_count := 0
	for md in merged_decks:
		_add_box_shape(_walkable_body, md)
		w_deck_count += 1
	for pw in passthrough_walkables:
		_add_box_shape(_walkable_body, pw)
		w_deck_count += 1

	var step_count := 0
	for ss_step in stair_steps:
		if bool(ss_step.get("is_stair_ramp", false)):
			_add_stair_ramp_prism(_stair_ramps_body, ss_step)
		else:
			_add_box_shape(_stair_ramps_body, ss_step)
		step_count += 1

	# Reference flat walkable rects (for guardrail interior/corner probing)
	var walkable_aabbs := _collect_walkable_aabbs(merged_decks, passthrough_walkables)

	# 2. Guardrails + automatic L-corner 45-deg concave diverters + convex caps
	var g_res := _build_guardrails_and_corner_bevels(all_guardrails, walkable_aabbs)

	# 3. Solid terrain & foundations
	var s_count := 0
	for ss in all_solids:
		var sid := str(ss.get("id", ""))
		var target_body := _buildings_body if sid.begins_with("Fnd_") else _solid_body
		_add_solid_shape(target_body, ss, false)
		s_count += 1
		if bool(ss.get("register_entity", false)):
			registered_solid_entities.append({
				"id": sid,
				"tier": str(ss.get("tier", "+24m")),
				"shape": str(ss.get("shape", "box")),
				"pos": ss.get("pos", Vector3.ZERO),
				"size": ss.get("size", Vector3.ONE),
				"radius": float(ss.get("radius", 0.5)),
				"height": float(ss.get("height", 1.0)),
				"yaw": float(ss.get("yaw", 0.0)),
			})

	# 4. Props (box props receive rounded outer corners; slim awning posts stay slim cylinders r <= 0.14m)
	# Kept on LAYER_SOLID without LAYER_CAMERA_WALL so thin lamps/crates/awnings do not snap the camera arm.
	# Tall monumental landmarks (e.g., GiantWindmillTower 18m) also receive a camera-only blocker on LAYER_CAMERA_WALL.
	var p_count := 0
	var cam_blocker_count := 0
	for ps in all_props:
		_add_solid_shape(_props_body, ps, true)
		p_count += 1
		var pid := str(ps.get("id", "prop"))
		if pid == "GiantWindmillTower":
			_add_solid_shape(_camera_blockers_body, {
				"id": "CamBlocker_GiantWindmillTower",
				"shape": "cylinder",
				"radius": 3.25,
				"height": 17.5,
				"pos": ps.get("pos", Vector3.ZERO),
				"yaw": float(ps.get("yaw", 0.0)),
			}, false)
			cam_blocker_count += 1
		registered_solid_entities.append({
			"id": pid,
			"tier": str(ps.get("tier", "+24m")),
			"shape": str(ps.get("shape", "box")),
			"pos": ps.get("pos", Vector3.ZERO),
			"size": ps.get("size", Vector3.ONE),
			"radius": float(ps.get("radius", 0.45)),
			"height": float(ps.get("height", 1.0)),
			"yaw": float(ps.get("yaw", 0.0)),
		})

	# 5. Water audit sheet
	var wt_count := 0
	for wts in all_waters:
		_add_box_shape(_water_audit_body, wts)
		wt_count += 1

	# 6. Building true wall_segments (Y in [0.16, 2.08m]) + rounded outer corners + concave diverter bevels
	#    + Full-height camera-only blockers on BuildingCameraBlockersBody (LAYER_CAMERA_WALL only; never LAYER_SOLID)
	var b_seg_count := 0
	var b_bevel_count := 0
	var b_fp_map: Dictionary = wall_footprints.get("buildings", {}) as Dictionary
	var exported_buildings: Array[Dictionary] = []
	var exported_building_corners: Array[Dictionary] = []

	for br in all_buildings:
		var br_id := str(br.get("id", ""))
		if br_id == "plaza_house_02" or br_id == "plaza_house_04":
			continue
		var bres := _build_building_wall_colliders(br, b_fp_map)
		var segs_added := int(bres["wall_count"])
		var bev_added := int(bres["bevel_count"])
		b_seg_count += segs_added
		b_bevel_count += bev_added
		cam_blocker_count += int(bres.get("cam_blocker_count", 0))
		for cr in (bres["corners"] as Array):
			exported_building_corners.append(cr as Dictionary)
		exported_buildings.append({
			"id": str(br.get("id", "")),
			"asset_id": str(br.get("asset_id", "")),
			"tier": str(br.get("tier", "")),
			"pos": br.get("pos", Vector3.ZERO),
			"yaw_deg": float(br.get("yaw_deg", 0.0)),
			"w": float(br.get("w", 6.0)),
			"h": float(br.get("h", 6.0)),
			"d": float(br.get("d", 6.0)),
			"wall_collider_count": segs_added,
			"concave_bevel_count": bev_added,
		})

	# 7. Register ONLY small_prop occluders (thin awnings, oak trees, standalone lamps/pennants/ropes);
	#    NEVER buildings or whole Route B market stalls (which instead get camera-wall canopy blockers).
	cam_blocker_count += _register_small_prop_occluders(plaza_builder, mid_builder, harbor_builder, all_props)

	_summary_stats = {
		"walkable_decks_before_merge": int(merge_res["decks_before"]),
		"walkable_decks_after_merge": int(merge_res["decks_after"]),
		"walkable_merge_per_tier": merge_res.get("merge_per_tier", {}),
		"walkable_total_before_merge": all_walkables.size(),
		"walkable_total_after_merge": w_deck_count + step_count,
		"walkable_colliders": w_deck_count + step_count,
		"stair_step_colliders": step_count,
		"guardrail_colliders": int(g_res["base_count"]),
		"guardrail_concave_bevels": int(g_res["concave_count"]),
		"guardrail_convex_caps": int(g_res["convex_count"]),
		"solid_colliders": s_count,
		"prop_colliders": p_count,
		"building_wall_colliders": b_seg_count,
		"building_concave_bevels": b_bevel_count,
		"building_camera_blockers": cam_blocker_count,
		"buildings_covered": all_buildings.size(),
		"water_audit_colliders": wt_count,
		"occluder_groups": registered_occluders.size(),
	}
	_exported_specs = {
		"walkables_merged": merged_decks,
		"walkables_passthrough": passthrough_walkables,
		"stair_steps": stair_steps,
		"stairs_meta": all_stairs_meta,
		"guardrails": all_guardrails,
		"solids": all_solids,
		"props": all_props,
		"buildings": exported_buildings,
		"building_corners": exported_building_corners,
		"guardrail_corners": g_res["corners"],
		"stats": _summary_stats,
	}
	return _summary_stats


func get_collision_export_spec() -> Dictionary:
	return _exported_specs


func get_buildings_body_rid() -> RID:
	return _buildings_body.get_rid() if _buildings_body != null else RID()


func get_stair_ramps_body_rid() -> RID:
	return _stair_ramps_body.get_rid() if _stair_ramps_body != null else RID()


func get_walkable_body() -> StaticBody3D:
	return _walkable_body


func get_stair_ramps_body() -> StaticBody3D:
	return _stair_ramps_body


func get_solid_body() -> StaticBody3D:
	return _solid_body


func get_guardrail_body() -> StaticBody3D:
	return _guardrail_body


func get_buildings_body() -> StaticBody3D:
	return _buildings_body


func get_camera_blockers_body() -> StaticBody3D:
	return _camera_blockers_body


func get_camera_blockers_body_rid() -> RID:
	return _camera_blockers_body.get_rid() if _camera_blockers_body != null else RID()


# ---------------------------------------------------------------------------
# 1. Coplanar Horizontal Walkable Deck Merging (Zero Seam Step)
# ---------------------------------------------------------------------------
func _merge_coplanar_walkables(all_walkables: Array[Dictionary]) -> Dictionary:
	var stair_steps: Array[Dictionary] = []
	var passthrough: Array[Dictionary] = []
	var grouped: Dictionary = {} # y_key_cm -> Array[Dictionary]
	var decks_before := 0

	for ws in all_walkables:
		if bool(ws.get("is_stair_step", false)):
			stair_steps.append(ws)
			continue
		if ws.has("basis") and ws["basis"] is Basis:
			var b := ws["basis"] as Basis
			if absf((b * Vector3.UP).y - 1.0) > 0.002:
				passthrough.append(ws)
				continue
			# Check if basis is axis-aligned yaw 0/90/180/-90
			var bx := absf(b.x.x)
			var bz := absf(b.z.z)
			var is_aa := (bx > 0.999 and bz > 0.999) or (absf(b.x.z) > 0.999 and absf(b.z.x) > 0.999)
			if not is_aa:
				passthrough.append(ws)
				continue
		var yaw := float(ws.get("yaw", 0.0))
		var ym := fposmod(absf(yaw), 90.0)
		if ym > 0.2 and absf(ym - 90.0) > 0.2:
			passthrough.append(ws)
			continue

		var pos := ws.get("pos", Vector3.ZERO) as Vector3
		var sz := ws.get("size", Vector3.ONE) as Vector3
		var swap_xz := (absf(fposmod(absf(yaw), 180.0) - 90.0) < 0.5)
		var wx := sz.z if swap_xz else sz.x
		var wz := sz.x if swap_xz else sz.z
		var y_top := pos.y + sz.y * 0.5
		var y_key := int(round(y_top * 100.0))
		if not grouped.has(y_key):
			grouped[y_key] = []
		(grouped[y_key] as Array).append({
			"id": str(ws.get("id", "deck")),
			"x0": pos.x - wx * 0.5,
			"x1": pos.x + wx * 0.5,
			"z0": pos.z - wz * 0.5,
			"z1": pos.z + wz * 0.5,
			"y_top": y_top,
			"thick": sz.y,
		})
		decks_before += 1

	var merged_decks: Array[Dictionary] = []
	var merge_per_tier: Dictionary = {}
	var y_keys := grouped.keys()
	y_keys.sort()

	for yk in y_keys:
		var rects := grouped[yk] as Array
		var tier_before := rects.size()
		var tier_start_idx := merged_decks.size()
		var exact_y := float(yk) / 100.0
		var min_thick := 1.2
		for r_v in rects:
			var rd := r_v as Dictionary
			min_thick = minf(min_thick, float(rd["thick"]))
			exact_y = float(rd["y_top"]) # Preserve exact spec elevation
		var eff_thick := clampf(min_thick, 0.36, 0.56)

		var xs := _unique_sorted_coords(rects, "x0", "x1", 0.008)
		var zs := _unique_sorted_coords(rects, "z0", "z1", 0.008)
		var nx := xs.size() - 1
		var nz := zs.size() - 1
		if nx <= 0 or nz <= 0:
			continue

		var valid: Array = []
		var needed: Array = []
		for ix in range(nx):
			var vcol: Array[bool] = []
			var ncol: Array[bool] = []
			var xm := (xs[ix] + xs[ix + 1]) * 0.5
			for iz in range(nz):
				var zm := (zs[iz] + zs[iz + 1]) * 0.5
				var inside := false
				for r_v in rects:
					var rd := r_v as Dictionary
					if xm >= float(rd["x0"]) - 0.004 and xm <= float(rd["x1"]) + 0.004 and zm >= float(rd["z0"]) - 0.004 and zm <= float(rd["z1"]) + 0.004:
						inside = true
						break
				vcol.append(inside)
				ncol.append(inside)
			valid.append(vcol)
			needed.append(ncol)

		var piece_idx := 0
		while true:
			var best_gain := 0.0
			var best_total := 0.0
			var best_box := Vector4i(-1, -1, -1, -1)
			for ix0 in range(nx):
				for iz0 in range(nz):
					if not (valid[ix0] as Array)[iz0]:
						continue
					var max_iz := nz - 1
					for ix1 in range(ix0, nx):
						if not (valid[ix1] as Array)[iz0]:
							break
						var iz1 := iz0
						while iz1 <= max_iz and (valid[ix1] as Array)[iz1]:
							iz1 += 1
						max_iz = iz1 - 1
						if max_iz < iz0:
							break
						var gain := 0.0
						for ax in range(ix0, ix1 + 1):
							var w_cell := xs[ax + 1] - xs[ax]
							var ncol_ax := needed[ax] as Array
							for az in range(iz0, max_iz + 1):
								if ncol_ax[az]:
									gain += w_cell * (zs[az + 1] - zs[az])
						if gain <= 1e-6:
							continue
						var tot := (xs[ix1 + 1] - xs[ix0]) * (zs[max_iz + 1] - zs[iz0])
						if gain > best_gain + 1e-5 or (absf(gain - best_gain) <= 1e-5 and tot > best_total):
							best_gain = gain
							best_total = tot
							best_box = Vector4i(ix0, ix1, iz0, max_iz)

			if best_box.x < 0:
				break
			for ax in range(best_box.x, best_box.y + 1):
				var ncol_m := needed[ax] as Array
				for az in range(best_box.z, best_box.w + 1):
					ncol_m[az] = false

			var rx0 := xs[best_box.x]
			var rx1 := xs[best_box.y + 1]
			var rz0 := zs[best_box.z]
			var rz1 := zs[best_box.w + 1]
			merged_decks.append({
				"id": "MergedDeck_Y%d_%d" % [yk, piece_idx],
				"pos": Vector3((rx0 + rx1) * 0.5, exact_y - eff_thick * 0.5, (rz0 + rz1) * 0.5),
				"size": Vector3(rx1 - rx0, eff_thick, rz1 - rz0),
				"yaw": 0.0,
				"y_top": exact_y,
			})
			piece_idx += 1
		merge_per_tier[str(yk)] = {"before": tier_before, "after": merged_decks.size() - tier_start_idx}

	return {
		"merged_decks": merged_decks,
		"passthrough": passthrough,
		"stair_steps": stair_steps,
		"decks_before": decks_before,
		"decks_after": merged_decks.size(),
		"merge_per_tier": merge_per_tier,
	}


func _unique_sorted_coords(rects: Array, k0: String, k1: String, tol: float) -> Array[float]:
	var raw: Array[float] = []
	for r_v in rects:
		var rd := r_v as Dictionary
		raw.append(float(rd[k0]))
		raw.append(float(rd[k1]))
	raw.sort()
	var out: Array[float] = []
	for v in raw:
		if out.is_empty() or absf(v - out[out.size() - 1]) > tol:
			out.append(v)
	return out


func _collect_walkable_aabbs(merged_decks: Array[Dictionary], passthrough: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for md in merged_decks:
		var p := md["pos"] as Vector3
		var sz := md["size"] as Vector3
		out.append({
			"x0": p.x - sz.x * 0.5, "x1": p.x + sz.x * 0.5,
			"z0": p.z - sz.z * 0.5, "z1": p.z + sz.z * 0.5,
			"y_top": p.y + sz.y * 0.5,
			"yaw": 0.0, "center": p, "half": sz * 0.5, "inv_b": Basis.IDENTITY,
		})
	for pw in passthrough:
		var p := pw["pos"] as Vector3
		var sz := pw["size"] as Vector3
		var b := (pw["basis"] as Basis) if (pw.has("basis") and pw["basis"] is Basis) else Basis(Vector3.UP, deg_to_rad(float(pw.get("yaw", 0.0))))
		out.append({
			"center": p, "half": sz * 0.5, "inv_b": b.inverse(),
			"y_top": p.y + sz.y * 0.5,
		})
	return out


func _is_point_over_walkable(wx: float, wz: float, ref_y: float, walkable_aabbs: Array[Dictionary]) -> bool:
	for wa in walkable_aabbs:
		if absf(float(wa["y_top"]) - ref_y) > 0.95:
			continue
		var c := wa["center"] as Vector3
		var h := wa["half"] as Vector3
		var ib := wa["inv_b"] as Basis
		var loc := ib * Vector3(wx - c.x, 0.0, wz - c.z)
		if absf(loc.x) <= h.x - 0.04 and absf(loc.z) <= h.z - 0.04:
			return true
	return false


# ---------------------------------------------------------------------------
# 2. Building Wall Segments + Rounded Outer Corners + Concave Bevel Diverters
# ---------------------------------------------------------------------------
func _build_building_wall_colliders(br: Dictionary, b_fp_map: Dictionary) -> Dictionary:
	var bid := str(br.get("id", ""))
	var asset_id := str(br.get("asset_id", ""))
	var tier := str(br.get("tier", "+24m"))
	var bpos := br.get("pos", Vector3.ZERO) as Vector3
	var yaw_deg := float(br.get("yaw_deg", 0.0))
	var w := float(br.get("w", 6.0))
	var h := float(br.get("h", 6.0))
	var d := float(br.get("d", 6.0))
	var rot_b := Basis(Vector3.UP, deg_to_rad(yaw_deg))

	var wall_count := 0
	var bevel_count := 0
	var out_corners: Array[Dictionary] = []

	var fp_entry: Dictionary = b_fp_map.get(asset_id, {}) as Dictionary
	var wall_segs: Array = fp_entry.get("wall_segments", []) as Array

	if not wall_segs.is_empty():
		var seg_rects: Array[Dictionary] = []
		for seg_v in wall_segs:
			var seg := seg_v as Dictionary
			var cx := float(seg.get("cx", 0.0))
			var cz := float(seg.get("cz", 0.0))
			var sx := maxf(0.18, float(seg.get("sx", 1.0)))
			var sz := maxf(0.18, float(seg.get("sz", 1.0)))
			var seg_h := maxf(2.6, minf(h, float(seg.get("y1", 2.4)) + 0.6))
			if asset_id == "b_house_04":
				# 2F wrap-around balcony sits at y=2.36..2.96; 2F core wall is handled by R24ExteriorStairsBuilder gr_2f_core
				seg_h = minf(2.12, float(seg.get("y1", 2.0)))
			elif asset_id == "b_cliff_carved_b":
				# 2F covered cliff balcony sits at y=2.04; 2F wall is handled by R24ExteriorStairsBuilder gr_2f_wall
				seg_h = minf(1.88, float(seg.get("y1", 1.88)))
			seg_rects.append({
				"cx": cx, "cz": cz, "sx": sx, "sz": sz, "h": seg_h,
				"x0": cx - sx * 0.5, "x1": cx + sx * 0.5,
				"z0": cz - sz * 0.5, "z1": cz + sz * 0.5,
			})

		for si in range(seg_rects.size()):
			var sr := seg_rects[si]
			var cx := float(sr["cx"])
			var cz := float(sr["cz"])
			var sx := float(sr["sx"])
			var sz := float(sr["sz"])
			var seg_h := float(sr["h"])
			var w_center := bpos + rot_b * Vector3(cx, seg_h * 0.5, cz)

			# Check which of the 4 corners of this segment are truly exposed outer corners
			var x0 := float(sr["x0"])
			var x1 := float(sr["x1"])
			var z0 := float(sr["z0"])
			var z1 := float(sr["z1"])
			var corner_flags: Array[bool] = [
				_is_seg_corner_exposed(x0, z0, -1.0, -1.0, seg_rects),
				_is_seg_corner_exposed(x1, z0,  1.0, -1.0, seg_rects),
				_is_seg_corner_exposed(x1, z1,  1.0,  1.0, seg_rects),
				_is_seg_corner_exposed(x0, z1, -1.0,  1.0, seg_rects),
			]
			var r_chamfer := minf(OUTER_CORNER_RADIUS_M, minf(sx, sz) * 0.36)
			if r_chamfer >= 0.06 and (corner_flags[0] or corner_flags[1] or corner_flags[2] or corner_flags[3]):
				_add_rounded_box_analytical(_buildings_body, "%s_WallSeg_%d" % [bid, si], x0, x1, z0, z1, seg_h * 0.5, seg_h, r_chamfer, corner_flags, bpos, rot_b)
			else:
				_add_box_shape(_buildings_body, {
					"id": "%s_WallSeg_%d" % [bid, si],
					"pos": w_center,
					"size": Vector3(sx, seg_h, sz),
					"yaw": yaw_deg,
				})

			registered_solid_entities.append({
				"id": "%s_WallSeg_%d" % [bid, si],
				"tier": tier,
				"shape": "box",
				"pos": w_center,
				"size": Vector3(sx, seg_h, sz),
				"yaw": yaw_deg,
			})
			wall_count += 1

		# Concave inner corners -> sloped diverter bevels bridging recesses/alcoves cleanly
		var fp_corners: Array = fp_entry.get("corners", []) as Array
		var wall_top_h := 2.6
		if asset_id == "b_house_04":
			wall_top_h = 2.12
		elif asset_id == "b_cliff_carved_b":
			wall_top_h = 1.88
		for ci in range(fp_corners.size()):
			var cr := fp_corners[ci] as Dictionary
			var kind := str(cr.get("kind", "outer"))
			var lcx := float(cr.get("x", 0.0))
			var lcz := float(cr.get("z", 0.0))
			var on_arr := cr.get("outward_normal", [0.707, 0.707]) as Array
			var lnx := float(on_arr[0])
			var lnz := float(on_arr[1])
			var w_pt := bpos + rot_b * Vector3(lcx, 0.0, lcz)
			var w_nrm := (rot_b * Vector3(lnx, 0.0, lnz)).normalized()
			out_corners.append({
				"id": "%s_BldCorner_%d" % [bid, ci],
				"building_id": bid,
				"asset_id": asset_id,
				"tier": tier,
				"kind": kind,
				"pos": w_pt,
				"outward_normal": Vector2(w_nrm.x, w_nrm.z).normalized(),
				"source": "building",
			})
			if kind != "inner":
				continue

			var sx_dir := 1.0 if lnx >= 0.0 else -1.0
			var sz_dir := 1.0 if lnz >= 0.0 else -1.0
			var free_x := _measure_concave_leg(lcx, lcz, sx_dir, 0.0, 0.0, sz_dir, seg_rects, 0.90)
			var free_z := _measure_concave_leg(lcx, lcz, 0.0, sz_dir, sx_dir, 0.0, seg_rects, 0.90)
			if free_x < 0.10 or free_z < 0.10:
				continue

			var leg_x := 0.0
			var leg_z := 0.0
			if free_x < 0.50 and free_z >= 0.50:
				leg_x = free_x
				leg_z = minf(free_z, maxf(0.55, leg_x * 1.65))
			elif free_z < 0.50 and free_x >= 0.50:
				leg_z = free_z
				leg_x = minf(free_x, maxf(0.55, leg_z * 1.65))
			else:
				leg_x = minf(free_x, CONCAVE_BEVEL_LEG_M)
				leg_z = minf(free_z, CONCAVE_BEVEL_LEG_M)

			if leg_x < 0.14 or leg_z < 0.14:
				continue
			# Guard against filling inside an existing wall segment
			var mid_probe := Vector2(lcx + sx_dir * leg_x * 0.32, lcz + sz_dir * leg_z * 0.32)
			if _point_in_seg_rects(mid_probe.x, mid_probe.y, seg_rects, -0.02):
				continue

			var p_a := Vector2(lcx + sx_dir * leg_x, lcz)
			var p_b := Vector2(lcx, lcz + sz_dir * leg_z)
			var span2d := p_b - p_a
			var bev_w := span2d.length()
			if bev_w >= 0.18:
				var t_dir := span2d / bev_w
				var n_cand := Vector2(-t_dir.y, t_dir.x)
				if n_cand.dot(Vector2(lnx, lnz)) < 0.0:
					n_cand = -n_cand
				var bev_thick := 0.12
				var bev_mid := (p_a + p_b) * 0.5 - n_cand * (bev_thick * 0.5)
				var z_col := Vector3(-t_dir.y, 0.0, t_dir.x)
				var local_b := Basis(Vector3(t_dir.x, 0.0, t_dir.y), Vector3.UP, z_col)
				_add_box_shape(_buildings_body, {
					"id": "%s_ConcaveBevel_%d" % [bid, bevel_count],
					"pos": bpos + rot_b * Vector3(bev_mid.x, wall_top_h * 0.5, bev_mid.y),
					"size": Vector3(bev_w + 0.02, wall_top_h, bev_thick),
					"basis": rot_b * local_b,
				})
				bevel_count += 1
	else:
		# Fallback rounded envelope if footprint missing
		var inset_w := maxf(1.2, w - 0.5)
		var inset_d := maxf(1.2, d - 0.5)
		var env_h := h * 0.9
		_add_rounded_box_analytical(_buildings_body, "%s_Envelope" % bid, -inset_w * 0.5, inset_w * 0.5, -inset_d * 0.5, inset_d * 0.5, env_h * 0.5, env_h, OUTER_CORNER_RADIUS_M, [true, true, true, true], bpos, rot_b)
		registered_solid_entities.append({
			"id": "%s_Envelope" % bid,
			"tier": tier,
			"shape": "box",
			"pos": bpos + Vector3(0.0, env_h * 0.5, 0.0),
			"size": Vector3(inset_w, env_h, inset_d),
			"yaw": yaw_deg,
		})
		wall_count += 1

	# Full-height camera-only blockers on BuildingCameraBlockersBody (LAYER_CAMERA_WALL only; never LAYER_SOLID)
	# Buildings are NEVER registered in registered_occluders (no whole-building translucency!).
	var cam_blocker_count := _add_building_camera_blockers(bid, asset_id, bpos, yaw_deg, rot_b, w, h, d, wall_segs, br)

	return {"wall_count": wall_count, "bevel_count": bevel_count, "cam_blocker_count": cam_blocker_count, "corners": out_corners}


func _add_building_camera_blockers(
	bid: String,
	asset_id: String,
	bpos: Vector3,
	yaw_deg: float,
	rot_b: Basis,
	w: float,
	h: float,
	d: float,
	wall_segs: Array,
	br: Dictionary
) -> int:
	if _camera_blockers_body == null:
		return 0
	var added := 0
	if asset_id == "b_cliff_gatehouse_c":
		# Keep central 4.4m x 4.2m stone archway open for smooth camera traversal; block left/right towers & lintel above 4.2m
		var clear_w := clampf(float(br.get("archway_clear_w_m", 4.4)), 2.4, w - 1.6)
		var clear_h := clampf(float(br.get("archway_clear_h_m", 4.2)), 2.8, h - 0.8)
		var tower_w := maxf(1.2, (w - clear_w) * 0.5)
		var tower_off := (clear_w + tower_w) * 0.5
		for sgn in [-1.0, 1.0]:
			var side_tag := "L" if sgn < 0.0 else "R"
			_add_box_shape(_camera_blockers_body, {
				"id": "%s_CamTower_%s" % [bid, side_tag],
				"pos": bpos + rot_b * Vector3(sgn * tower_off, h * 0.5, 0.0),
				"size": Vector3(tower_w, h, d),
				"yaw": yaw_deg,
			})
			added += 1
		var lintel_h := maxf(0.4, h - clear_h)
		_add_box_shape(_camera_blockers_body, {
			"id": "%s_CamArchLintel" % bid,
			"pos": bpos + rot_b * Vector3(0.0, clear_h + lintel_h * 0.5, 0.0),
			"size": Vector3(clear_w + 0.08, lintel_h, d),
			"yaw": yaw_deg,
		})
		added += 1
		return added

	if not wall_segs.is_empty():
		for si in range(wall_segs.size()):
			var seg := wall_segs[si] as Dictionary
			var cx := float(seg.get("cx", 0.0))
			var cz := float(seg.get("cz", 0.0))
			var sx := maxf(0.18, float(seg.get("sx", 1.0)))
			var sz := maxf(0.18, float(seg.get("sz", 1.0)))
			_add_box_shape(_camera_blockers_body, {
				"id": "%s_CamWall_%d" % [bid, si],
				"pos": bpos + rot_b * Vector3(cx, h * 0.5, cz),
				"size": Vector3(sx, h, sz),
				"yaw": yaw_deg,
			})
			added += 1
		# Do not blanket exterior-stair & wrap-around balcony buildings (b_house_04, b_cliff_carved_b) with a full w*d CamRoof
		# box above y=2.35m; their _CamWall_* shapes already span full 0..h over true core walls/cliff without trapping stair cameras.
		if asset_id != "b_house_04" and asset_id != "b_cliff_carved_b":
			var eave_y := 2.35
			if h > eave_y + 0.25:
				var roof_h := h - eave_y
				_add_box_shape(_camera_blockers_body, {
					"id": "%s_CamRoof" % bid,
					"pos": bpos + rot_b * Vector3(0.0, eave_y + roof_h * 0.5, 0.0),
					"size": Vector3(maxf(1.0, w - 0.14), roof_h, maxf(1.0, d - 0.14)),
					"yaw": yaw_deg,
				})
				added += 1
	else:
		_add_box_shape(_camera_blockers_body, {
			"id": "%s_CamEnv" % bid,
			"pos": bpos + rot_b * Vector3(0.0, h * 0.5, 0.0),
			"size": Vector3(maxf(1.2, w - 0.20), h, maxf(1.2, d - 0.20)),
			"yaw": yaw_deg,
		})
		added += 1
	return added


func _is_whole_market_stall_prop(ps: Dictionary, meshes: Array[MeshInstance3D]) -> bool:
	var ps_id := str(ps.get("id", "")).to_lower()
	if ps_id.begins_with("plaza_stall") or ps_id.begins_with("plaza_cart") or "_stall_" in ps_id:
		return true
	for mi in meshes:
		var cur: Node = mi
		for _depth in range(5):
			if cur == null:
				break
			if str(cur.name).begins_with("Stall_"):
				return true
			cur = cur.get_parent()
	return false


func _find_stall_root_node(mi: MeshInstance3D) -> Node3D:
	var cur: Node = mi
	for _depth in range(5):
		if cur == null:
			break
		if cur is Node3D and str(cur.name).begins_with("Stall_"):
			return cur as Node3D
		cur = cur.get_parent()
	return null


func _add_stall_camera_blocker(ps: Dictionary, meshes: Array[MeshInstance3D]) -> int:
	if _camera_blockers_body == null or meshes.is_empty():
		return 0
	var base_id := str(ps.get("id", "MarketStall")).replace("_Counter", "")
	var stall_root := _find_stall_root_node(meshes[0])
	var world_aabb := _compute_meshes_world_aabb(meshes, AABB(ps.get("pos", Vector3.ZERO) as Vector3 - Vector3(1.5, 0.0, 1.5), Vector3(3.0, 3.0, 3.0)))
	if stall_root != null:
		var stall_xf := stall_root.global_transform if stall_root.is_inside_tree() else _local_chain_transform(stall_root)
		var inv_xf := stall_xf.affine_inverse()
		var has_loc := false
		var loc_aabb := AABB()
		for mi in meshes:
			if mi == null or not is_instance_valid(mi) or mi.mesh == null:
				continue
			var la := mi.mesh.get_aabb()
			var m_xf := mi.global_transform if mi.is_inside_tree() else _local_chain_transform(mi)
			var rel_xf := inv_xf * m_xf
			for i in range(8):
				var pt := rel_xf * la.get_endpoint(i)
				if not has_loc:
					loc_aabb = AABB(pt, Vector3.ZERO)
					has_loc = true
				else:
					loc_aabb = loc_aabb.expand(pt)
		if has_loc:
			var y0 := maxf(1.38, loc_aabb.position.y)
			var y1 := loc_aabb.end.y - 0.10
			if y1 > y0 + 0.20:
				var c_loc := Vector3(loc_aabb.get_center().x, (y0 + y1) * 0.5, loc_aabb.get_center().z)
				_add_box_shape(_camera_blockers_body, {
					"id": "CamBlocker_%s" % base_id,
					"pos": stall_xf * c_loc,
					"size": Vector3(maxf(0.8, loc_aabb.size.x * 0.84), y1 - y0, maxf(0.8, loc_aabb.size.z * 0.84)),
					"basis": stall_xf.basis.orthonormalized(),
				})
				return 1
	var wy0 := world_aabb.position.y + 1.38
	var wy1 := world_aabb.end.y - 0.10
	if wy1 > wy0 + 0.20:
		_add_box_shape(_camera_blockers_body, {
			"id": "CamBlocker_%s" % base_id,
			"pos": Vector3(world_aabb.get_center().x, (wy0 + wy1) * 0.5, world_aabb.get_center().z),
			"size": Vector3(maxf(0.8, world_aabb.size.x * 0.84), wy1 - wy0, maxf(0.8, world_aabb.size.z * 0.84)),
			"yaw": float(ps.get("yaw", 0.0)),
		})
		return 1
	return 0


func _register_small_prop_occluders(
	plaza_builder: R24PlazaAndHorizonBuilder,
	mid_builder: R24MidCliffBuilder,
	harbor_builder: R24HarborLowerBuilder,
	all_props: Array[Dictionary]
) -> int:
	var seen_mesh_ids: Dictionary = {}
	var stall_cam_blockers := 0

	# 1. Thin standalone shop awnings (NEVER whole voxel market stalls such as plaza_stall_* / Stall_*)
	for ps in all_props:
		if not ps.has("occluder_meshes"):
			continue
		var raw_meshes: Variant = ps.get("occluder_meshes", [])
		if not (raw_meshes is Array):
			continue
		var valid_meshes: Array[MeshInstance3D] = []
		for mv in (raw_meshes as Array):
			var mi := mv as MeshInstance3D
			if mi != null and is_instance_valid(mi) and mi.mesh != null:
				valid_meshes.append(mi)
		if valid_meshes.is_empty():
			continue
		if _is_whole_market_stall_prop(ps, valid_meshes):
			stall_cam_blockers += _add_stall_camera_blocker(ps, valid_meshes)
			continue
		for mi in valid_meshes:
			_make_mesh_batch_safe_for_fade(mi)
			seen_mesh_ids[mi.get_instance_id()] = true
		var ppos := ps.get("pos", Vector3.ZERO) as Vector3
		var psz := ps.get("size", Vector3(2.4, 2.6, 2.4)) as Vector3
		var fallback := AABB(ppos - psz * 0.5, psz)
		var world_aabb := _compute_meshes_world_aabb(valid_meshes, fallback)
		registered_occluders.append({
			"id": str(ps.get("id", "SmallPropAwning")),
			"kind": "small_prop",
			"subkind": "awning",
			"meshes": valid_meshes,
			"pos": world_aabb.get_center(),
			"radius": world_aabb.size.length() * 0.5,
			"aabb": world_aabb,
		})

	# 2. Oak trees & any standalone lamp/pennant/rope MeshInstance3Ds (never merged tier-wide deck/crate batches)
	for b_root in [plaza_builder, mid_builder, harbor_builder]:
		if b_root == null:
			continue
		var stack: Array[Node] = [b_root]
		while not stack.is_empty():
			var cur := stack.pop_back() as Node
			var nm := str(cur.name)
			if cur is Node3D and (nm.begins_with("R21Oak_") or nm.begins_with("UpperLamp_") or nm.begins_with("MidLamp_") or nm.begins_with("HarborLamp_") or nm.begins_with("BridgePostLamp_") or nm.begins_with("Pennant_") or nm.begins_with("FestiveRope_")):
				var meshes: Array[MeshInstance3D] = []
				_collect_meshes(cur, meshes)
				var unique_meshes: Array[MeshInstance3D] = []
				for mi in meshes:
					if mi != null and is_instance_valid(mi) and mi.mesh != null and not seen_mesh_ids.has(mi.get_instance_id()):
						unique_meshes.append(mi)
				if not unique_meshes.is_empty():
					var n3 := cur as Node3D
					var fallback_pos := n3.global_position if n3.is_inside_tree() else n3.position
					var world_aabb := _compute_meshes_world_aabb(unique_meshes, AABB(fallback_pos - Vector3(1.0, 0.0, 1.0), Vector3(2.0, 4.0, 2.0)))
					var max_horiz := maxf(world_aabb.size.x, world_aabb.size.z)
					if max_horiz <= 8.5:
						for mi in unique_meshes:
							_make_mesh_batch_safe_for_fade(mi)
							seen_mesh_ids[mi.get_instance_id()] = true
						var subk := "oak_tree" if nm.begins_with("R21Oak_") else ("lamp" if "Lamp" in nm else "pennant")
						registered_occluders.append({
							"id": nm,
							"kind": "small_prop",
							"subkind": subk,
							"meshes": unique_meshes,
							"pos": world_aabb.get_center(),
							"radius": max_horiz * 0.5,
							"aabb": world_aabb,
						})
				continue
			for ch in cur.get_children():
				stack.append(ch)
	return stall_cam_blockers


func _make_mesh_batch_safe_for_fade(mi: MeshInstance3D) -> void:
	if mi == null or mi.mesh == null:
		return
	if mi.material_override != null:
		mi.material_override = mi.material_override.duplicate(false) as Material
		return
	if mi.mesh.get_surface_count() > 0:
		var m0 := mi.get_surface_override_material(0)
		if m0 == null:
			m0 = mi.mesh.surface_get_material(0)
		if m0 != null:
			mi.set_surface_override_material(0, m0.duplicate(false) as Material)


func _compute_meshes_world_aabb(meshes: Array[MeshInstance3D], fallback: AABB) -> AABB:
	var has_any := false
	var out := AABB()
	for mi in meshes:
		if mi == null or not is_instance_valid(mi) or mi.mesh == null:
			continue
		var la := mi.mesh.get_aabb()
		var xf := mi.global_transform if mi.is_inside_tree() else _local_chain_transform(mi)
		for i in range(8):
			var pt := xf * la.get_endpoint(i)
			if not has_any:
				out = AABB(pt, Vector3.ZERO)
				has_any = true
			else:
				out = out.expand(pt)
	return out if has_any else fallback


func _local_chain_transform(node: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur is Node3D:
		xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
		if cur is R24WindbellTownBuilder:
			break
	return xf


func _point_in_seg_rects(px: float, pz: float, rects: Array[Dictionary], pad: float = 0.0) -> bool:
	for r in rects:
		if px >= float(r["x0"]) - pad and px <= float(r["x1"]) + pad and pz >= float(r["z0"]) - pad and pz <= float(r["z1"]) + pad:
			return true
	return false


func _is_seg_corner_exposed(vx: float, vz: float, sx_dir: float, sz_dir: float, rects: Array[Dictionary]) -> bool:
	if _point_in_seg_rects(vx + sx_dir * 0.06, vz + sz_dir * 0.06, rects, 0.0):
		return false
	if _point_in_seg_rects(vx + sx_dir * 0.06, vz - sz_dir * 0.05, rects, 0.0):
		return false
	if _point_in_seg_rects(vx - sx_dir * 0.05, vz + sz_dir * 0.06, rects, 0.0):
		return false
	return true


func _measure_concave_leg(
	cx: float,
	cz: float,
	dir_x: float,
	dir_z: float,
	walk_n_x: float,
	walk_n_z: float,
	rects: Array[Dictionary],
	max_dist: float
) -> float:
	var step := 0.04
	var d := step
	var last_valid := 0.0
	while d <= max_dist:
		var wx := cx + dir_x * d + walk_n_x * 0.06
		var wz := cz + dir_z * d + walk_n_z * 0.06
		var bx := cx + dir_x * d - walk_n_x * 0.04
		var bz := cz + dir_z * d - walk_n_z * 0.04
		if _point_in_seg_rects(wx, wz, rects, 0.0):
			break
		if not _point_in_seg_rects(bx, bz, rects, 0.01):
			break
		last_valid = d
		d += step
	return last_valid


func _add_rounded_box_analytical(
	body: StaticBody3D,
	base_name: String,
	x0: float,
	x1: float,
	z0: float,
	z1: float,
	y_center_offset: float,
	height_m: float,
	r: float,
	corner_flags: Array[bool],
	origin_pos: Vector3,
	rot_basis: Basis
) -> void:
	var sx := x1 - x0
	var sz := z1 - z0
	var cx := (x0 + x1) * 0.5
	var cz := (z0 + z1) * 0.5
	if sx <= 2.0 * r + 0.04 and sz <= 2.0 * r + 0.04 and (corner_flags[0] or corner_flags[1] or corner_flags[2] or corner_flags[3]):
		var cs := CollisionShape3D.new()
		cs.name = base_name
		var cyl := CylinderShape3D.new()
		cyl.radius = minf(sx, sz) * 0.5
		cyl.height = height_m
		cs.shape = cyl
		cs.transform = Transform3D(rot_basis, origin_pos + rot_basis * Vector3(cx, y_center_offset, cz))
		body.add_child(cs)
		return

	if sx - 2.0 * r >= 0.03:
		_add_box_shape(body, {
			"id": "%s_BX" % base_name,
			"pos": origin_pos + rot_basis * Vector3(cx, y_center_offset, cz),
			"size": Vector3(sx - 2.0 * r, height_m, sz),
			"basis": rot_basis,
		})
	if sz - 2.0 * r >= 0.03:
		_add_box_shape(body, {
			"id": "%s_BZ" % base_name,
			"pos": origin_pos + rot_basis * Vector3(cx, y_center_offset, cz),
			"size": Vector3(sx, height_m, sz - 2.0 * r),
			"basis": rot_basis,
		})

	var corner_defs := [
		{"cc": Vector2(x0 + r, z0 + r), "bc": Vector2(x0 + r * 0.5, z0 + r * 0.5)},
		{"cc": Vector2(x1 - r, z0 + r), "bc": Vector2(x1 - r * 0.5, z0 + r * 0.5)},
		{"cc": Vector2(x1 - r, z1 - r), "bc": Vector2(x1 - r * 0.5, z1 - r * 0.5)},
		{"cc": Vector2(x0 + r, z1 - r), "bc": Vector2(x0 + r * 0.5, z1 - r * 0.5)},
	]
	for ci in range(4):
		var cdef := corner_defs[ci] as Dictionary
		if corner_flags[ci]:
			var cc := cdef["cc"] as Vector2
			var cs := CollisionShape3D.new()
			cs.name = "%s_C%d" % [base_name, ci]
			var cyl := CylinderShape3D.new()
			cyl.radius = r
			cyl.height = height_m
			cs.shape = cyl
			cs.transform = Transform3D(rot_basis, origin_pos + rot_basis * Vector3(cc.x, y_center_offset, cc.y))
			body.add_child(cs)
		else:
			var bc := cdef["bc"] as Vector2
			_add_box_shape(body, {
				"id": "%s_Q%d" % [base_name, ci],
				"pos": origin_pos + rot_basis * Vector3(bc.x, y_center_offset, bc.y),
				"size": Vector3(r + 0.01, height_m, r + 0.01),
				"basis": rot_basis,
			})


# ---------------------------------------------------------------------------
# 3. Guardrails + Automatic Concave L-Corner Diverters & Convex Endcaps
# ---------------------------------------------------------------------------
func _build_guardrails_and_corner_bevels(all_guardrails: Array[Dictionary], walkable_aabbs: Array[Dictionary]) -> Dictionary:
	var base_count := 0
	var rail_segs: Array[Dictionary] = []

	for gs in all_guardrails:
		if str(gs.get("shape", "box")) == "cylinder":
			_add_solid_shape(_guardrail_body, gs, false)
			base_count += 1
			continue
		_add_box_shape(_guardrail_body, gs)
		base_count += 1

		if bool(gs.get("is_stair_rail", false)) or bool(gs.get("is_stair_flare", false)):
			continue
		if gs.has("basis") and gs["basis"] is Basis:
			var b := gs["basis"] as Basis
			if absf((b * Vector3.UP).y - 1.0) > 0.02:
				continue

		var pos := gs.get("pos", Vector3.ZERO) as Vector3
		var sz := gs.get("size", Vector3.ONE) as Vector3
		var yaw := float(gs.get("yaw", 0.0))
		var b2 := Basis(Vector3.UP, deg_to_rad(yaw))
		var long_axis := (b2 * Vector3.RIGHT) if sz.x >= sz.z else (b2 * Vector3.BACK)
		var half_len := maxf(sz.x, sz.z) * 0.5
		if half_len < 0.25:
			continue
		var dir2 := Vector2(long_axis.x, long_axis.z).normalized()
		var p2 := Vector2(pos.x, pos.z)
		rail_segs.append({
			"id": str(gs.get("id", "Rail")),
			"a": p2 - dir2 * half_len,
			"b": p2 + dir2 * half_len,
			"dir": dir2,
			"y_mid": pos.y,
			"y_base": pos.y - sz.y * 0.5 + 0.1,
			"height": sz.y,
			"thick": minf(sz.x, sz.z),
		})

	var concave_count := 0
	var convex_count := 0
	var exported_corners: Array[Dictionary] = []
	var seen_pts: Array[Vector3] = []

	for i in range(rail_segs.size()):
		var g1 := rail_segs[i]
		for j in range(i + 1, rail_segs.size()):
			var g2 := rail_segs[j]
			if absf(float(g1["y_base"]) - float(g2["y_base"])) > 0.85:
				continue
			var d1 := g1["dir"] as Vector2
			var d2 := g2["dir"] as Vector2
			var dot_v := absf(d1.dot(d2))
			if dot_v > 0.78:
				continue # nearly parallel

			var a1 := g1["a"] as Vector2
			var b1 := g1["b"] as Vector2
			var a2 := g2["a"] as Vector2
			var b2 := g2["b"] as Vector2
			if _seg_to_seg_dist_2d(a1, b1, a2, b2) > 0.65:
				continue

			var ix_pt := _line_intersect_2d(a1, d1, a2, d2)
			if ix_pt == Vector2(1e9, 1e9):
				continue
			# Verify intersection sits close to both segments
			if _pt_to_seg_dist_2d(ix_pt, a1, b1) > 0.75 or _pt_to_seg_dist_2d(ix_pt, a2, b2) > 0.75:
				continue

			var y_base := (float(g1["y_base"]) + float(g2["y_base"])) * 0.5
			if _has_near_pt3(seen_pts, Vector3(ix_pt.x, y_base, ix_pt.y), 0.55):
				continue
			seen_pts.append(Vector3(ix_pt.x, y_base, ix_pt.y))

			# Test 4 quadrant directions around intersection for walkable decks
			var leg1 := _away_along_seg_dir(ix_pt, a1, b1, d1)
			var leg2 := _away_along_seg_dir(ix_pt, a2, b2, d2)
			var cand_dirs: Array[Vector2] = [
				(leg1 + leg2).normalized(),
				(leg1 - leg2).normalized(),
				(-leg1 + leg2).normalized(),
				(-leg1 - leg2).normalized(),
			]
			var walk_quads: Array[Vector2] = []
			for cd in cand_dirs:
				var probe := ix_pt + cd * 0.65
				if _is_point_over_walkable(probe.x, probe.y, y_base, walkable_aabbs):
					walk_quads.append(cd)

			if walk_quads.size() == 1:
				# Closed inner L-corner on walkable side -> add 45-deg bevel diverter block (width ~ 0.65m)
				var bisec := walk_quads[0]
				var q_leg1 := leg1 if leg1.dot(bisec) > 0.0 else -leg1
				var q_leg2 := leg2 if leg2.dot(bisec) > 0.0 else -leg2
				var bev_leg := 0.48
				var p_a := ix_pt + q_leg1 * bev_leg
				var p_b := ix_pt + q_leg2 * bev_leg
				var bev_mid := (p_a + p_b) * 0.5
				var bev_span := p_b - p_a
				var bev_w := maxf(0.55, bev_span.length())
				var bev_yaw := rad_to_deg(atan2(-bev_span.y, bev_span.x))
				var y_mid := (float(g1["y_mid"]) + float(g2["y_mid"])) * 0.5
				var h_bev := maxf(float(g1["height"]), float(g2["height"]))
				_add_box_shape(_guardrail_body, {
					"id": "GuardConcaveBevel_%d" % concave_count,
					"pos": Vector3(bev_mid.x, y_mid, bev_mid.y),
					"size": Vector3(bev_w, h_bev, 0.24),
					"yaw": bev_yaw,
				})
				exported_corners.append({
					"id": "GuardConcave_%d" % concave_count,
					"tier": _tier_from_y(y_base),
					"kind": "inner",
					"pos": Vector3(ix_pt.x, y_base, ix_pt.y),
					"outward_normal": bisec.normalized(),
					"source": "guardrail",
				})
				concave_count += 1
			elif walk_quads.size() >= 2:
				# Protruding convex outer corner -> smooth cylindrical corner cap (r = 0.22m)
				var avg_walk := Vector2.ZERO
				for wq in walk_quads:
					avg_walk += wq
				if avg_walk.length_squared() < 0.01:
					avg_walk = walk_quads[0]
				avg_walk = avg_walk.normalized()
				var y_mid := (float(g1["y_mid"]) + float(g2["y_mid"])) * 0.5
				var h_cap := maxf(float(g1["height"]), float(g2["height"]))
				_add_solid_shape(_guardrail_body, {
					"id": "GuardConvexCap_%d" % convex_count,
					"shape": "cylinder",
					"radius": 0.22,
					"height": h_cap,
					"pos": Vector3(ix_pt.x, y_mid, ix_pt.y),
				}, false)
				exported_corners.append({
					"id": "GuardConvex_%d" % convex_count,
					"tier": _tier_from_y(y_base),
					"kind": "outer",
					"pos": Vector3(ix_pt.x, y_base, ix_pt.y),
					"outward_normal": avg_walk,
					"source": "guardrail",
				})
				convex_count += 1

	return {
		"base_count": base_count,
		"concave_count": concave_count,
		"convex_count": convex_count,
		"corners": exported_corners,
	}


func _away_along_seg_dir(ix: Vector2, a: Vector2, b: Vector2, dir: Vector2) -> Vector2:
	var mid := (a + b) * 0.5
	var to_mid := mid - ix
	return dir if to_mid.dot(dir) >= 0.0 else -dir


func _line_intersect_2d(p1: Vector2, d1: Vector2, p2: Vector2, d2: Vector2) -> Vector2:
	var det := d1.x * (-d2.y) - d1.y * (-d2.x)
	if absf(det) < 1e-5:
		return Vector2(1e9, 1e9)
	var rhs := p2 - p1
	var t := (rhs.x * (-d2.y) - rhs.y * (-d2.x)) / det
	return p1 + d1 * t


func _pt_to_seg_dist_2d(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 1e-8:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _seg_to_seg_dist_2d(a1: Vector2, b1: Vector2, a2: Vector2, b2: Vector2) -> float:
	return minf(
		minf(_pt_to_seg_dist_2d(a1, a2, b2), _pt_to_seg_dist_2d(b1, a2, b2)),
		minf(_pt_to_seg_dist_2d(a2, a1, b1), _pt_to_seg_dist_2d(b2, a1, b1))
	)


func _has_near_pt3(pts: Array[Vector3], q: Vector3, r: float) -> bool:
	for p in pts:
		if Vector2(p.x - q.x, p.z - q.z).length() < r and absf(p.y - q.y) < 1.0:
			return true
	return false


func _tier_from_y(y: float) -> String:
	if y < 6.0:
		return "0m"
	elif y < 18.0:
		return "+12m"
	elif y < 29.5:
		return "+24m"
	elif y < 40.5:
		return "+34m"
	return "+46m"


# ---------------------------------------------------------------------------
# Low-level Shape Helpers
# ---------------------------------------------------------------------------
func _collect_meshes(root: Node, out: Array[MeshInstance3D]) -> void:
	if root is MeshInstance3D:
		out.append(root as MeshInstance3D)
	for ch in root.get_children():
		_collect_meshes(ch, out)


func _make_static_body(bname: String, layer_bits: int) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = bname
	sb.collision_layer = layer_bits
	sb.collision_mask = 0
	add_child(sb)
	return sb


func _add_box_shape(body: StaticBody3D, spec: Dictionary) -> void:
	var cs := CollisionShape3D.new()
	cs.name = str(spec.get("id", "ColBox"))
	var box := BoxShape3D.new()
	box.size = spec.get("size", Vector3.ONE) as Vector3
	cs.shape = box
	var pos := spec.get("pos", Vector3.ZERO) as Vector3
	if spec.has("basis") and spec["basis"] is Basis:
		cs.transform = Transform3D(spec["basis"] as Basis, pos)
	else:
		cs.position = pos
		cs.rotation_degrees.y = float(spec.get("yaw", 0.0))
	body.add_child(cs)


func _add_solid_shape(body: StaticBody3D, spec: Dictionary, round_box_corners: bool = false) -> void:
	var kind := str(spec.get("shape", "box"))
	if kind == "cylinder":
		var cs := CollisionShape3D.new()
		cs.name = str(spec.get("id", "ColCyl"))
		var cyl := CylinderShape3D.new()
		cyl.radius = float(spec.get("radius", 0.5))
		cyl.height = float(spec.get("height", 1.0))
		cs.shape = cyl
		cs.position = spec.get("pos", Vector3.ZERO) as Vector3
		body.add_child(cs)
	elif round_box_corners:
		var sz := spec.get("size", Vector3.ONE) as Vector3
		var r := minf(0.18, minf(sz.x, sz.z) * 0.30)
		if r >= 0.08 and minf(sz.x, sz.z) >= 0.45:
			var pos := spec.get("pos", Vector3.ZERO) as Vector3
			var yaw := float(spec.get("yaw", 0.0))
			var rot_b := (spec["basis"] as Basis) if (spec.has("basis") and spec["basis"] is Basis) else Basis(Vector3.UP, deg_to_rad(yaw))
			_add_rounded_box_analytical(body, str(spec.get("id", "ColRoundProp")), -sz.x * 0.5, sz.x * 0.5, -sz.z * 0.5, sz.z * 0.5, 0.0, sz.y, r, [true, true, true, true], pos, rot_b)
		else:
			_add_box_shape(body, spec)
	else:
		_add_box_shape(body, spec)


func _add_stair_ramp_prism(body: StaticBody3D, spec: Dictionary) -> void:
	var p0 := spec.get("p0", Vector3.ZERO) as Vector3
	var p1 := spec.get("p1", Vector3.ZERO) as Vector3
	var dir_xz := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z)
	var horiz_len := dir_xz.length()
	if horiz_len < 0.05:
		return
	var fwd := dir_xz / horiz_len
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	var hw := float(spec.get("width_m", 3.0)) * 0.5
	var soffit := 0.42
	var shp := ConvexPolygonShape3D.new()
	shp.points = PackedVector3Array([
		p0 - right * hw,
		p0 + right * hw,
		p0 - right * hw - Vector3(0.0, soffit, 0.0),
		p0 + right * hw - Vector3(0.0, soffit, 0.0),
		p1 - right * hw,
		p1 + right * hw,
		p1 - right * hw - Vector3(0.0, soffit, 0.0),
		p1 + right * hw - Vector3(0.0, soffit, 0.0),
	])
	var cs := CollisionShape3D.new()
	cs.name = str(spec.get("id", "StairSmoothRamp"))
	cs.shape = shp
	body.add_child(cs)
	var yaw_val := float(spec.get("yaw", rad_to_deg(atan2(-fwd.z, fwd.x))))
	var p0_lip := float(spec.get("p0_lip", 0.24))
	var p1_lip := float(spec.get("p1_lip", 0.24))
	if p0_lip > 0.01:
		_add_box_shape(body, {
			"id": "%s_LipP0" % str(spec.get("stair_id", "Stair")),
			"pos": p0 - fwd * (p0_lip * 0.5) - Vector3(0.0, soffit * 0.5, 0.0),
			"size": Vector3(p0_lip + 0.04, soffit, hw * 2.0),
			"yaw": yaw_val,
		})
	if p1_lip > 0.01:
		_add_box_shape(body, {
			"id": "%s_LipP1" % str(spec.get("stair_id", "Stair")),
			"pos": p1 + fwd * (p1_lip * 0.5) - Vector3(0.0, soffit * 0.5, 0.0),
			"size": Vector3(p1_lip + 0.04, soffit, hw * 2.0),
			"yaw": yaw_val,
		})
