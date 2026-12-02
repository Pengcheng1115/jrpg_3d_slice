extends RefCounted

## Core Foliage MultiMesh Batcher, Building Cutaway Merger, Occlusion & Dynamic Light Culler.
## Owned by `WindbellCityScene` (`res://core/windbell_city_scene.gd`).
## NOTE: Intentionally omits `class_name` to prevent cyclic preload dependencies.

var _sc: Node3D = null
var _zone_node_cache: Dictionary = {}
var _last_light_cull_pos: Vector3 = Vector3(1e9, 1e9, 1e9)
var _last_light_cull_bid: String = "__init__"
var _last_light_cull_hero: int = -1
var _last_light_cull_cm: String = ""
var _r41_sb_cull_active: int = -1


func _init(sc: Node3D = null) -> void:
	_sc = sc

func _init_exterior_light_cache() -> void:
	_sc._ext_terrain_lights.clear()
	if _sc._exterior_root == null or not is_instance_valid(_sc._exterior_root):
		return
	var bld_roots: Dictionary = {}
	for b: Dictionary in _sc._buildings:
		var br: Node3D = b.get("root", null) as Node3D
		if br != null:
			bld_roots[br] = true
	var seen_ids: Dictionary = {}
	var tstack: Array[Node] = [_sc._exterior_root]
	while not tstack.is_empty():
		var tcur: Node = tstack.pop_back() as Node
		if bld_roots.has(tcur):
			continue
		for tch: Node in tcur.get_children():
			tstack.append(tch)
		if tcur is OmniLight3D:
			var tol: OmniLight3D = tcur as OmniLight3D
			tol.shadow_enabled = false
			if tol.omni_range <= 22.0:
				seen_ids[tol.get_instance_id()] = true
				_sc._ext_terrain_lights.append({
					"light": tol,
					"pos": tol.global_position,
					"last_on": -1,
				})
	for bld_l: Node in [
		_sc.harbor_market_builder, _sc.outskirts_builder,
		_sc.south_bay_builder, _sc.world_roads_builder, _sc.ch1_world_builder,
	]:
		if bld_l == null:
			continue
		for method_n: String in ["get_all_lights", "get_market_lights", "get_outskirts_lights"]:
			if bld_l.has_method(method_n):
				var arr_v: Variant = bld_l.call(method_n)
				if arr_v is Array:
					for lv: Variant in (arr_v as Array):
						if lv is OmniLight3D and is_instance_valid(lv as OmniLight3D):
							var ol: OmniLight3D = lv as OmniLight3D
							ol.shadow_enabled = false
							if not seen_ids.has(ol.get_instance_id()):
								seen_ids[ol.get_instance_id()] = true
								if String(ol.name).begins_with("MarketLight_"):
									ol.omni_range = minf(ol.omni_range, 8.8)
								_sc._ext_terrain_lights.append({
									"light": ol,
									"pos": ol.global_position,
									"last_on": -1,
								})

func _update_exterior_light_culling(cam_pos: Vector3) -> void:
	var is_hero: bool = (_sc.hero_cam != null and _sc.hero_cam.current)
	var hero_i: int = 1 if is_hero else 0
	var cur_bid: String = _sc._active_building_id
	var cur_cm: String = _sc._get_cam_mode() if _sc.has_method("_get_cam_mode") else "free_3d"
	if _sc.lighting_rig != null:
		if _sc.lighting_rig.has_method("apply_shadow_distance_for_mode"):
			_sc.lighting_rig.call("apply_shadow_distance_for_mode", is_hero, cur_cm, not cur_bid.is_empty())
		else:
			var sun: DirectionalLight3D = _sc.lighting_rig.get("sun_light") as DirectionalLight3D
			if sun != null and is_instance_valid(sun):
				var target_sh_dist: float = 125.0 if is_hero else (48.0 if (not cur_bid.is_empty() or cur_cm == "free_3d") else 60.0)
				if absf(sun.directional_shadow_max_distance - target_sh_dist) > 0.5:
					sun.directional_shadow_max_distance = target_sh_dist

	if (
		hero_i == _last_light_cull_hero
		and cur_bid == _last_light_cull_bid
		and cur_cm == _last_light_cull_cm
		and cam_pos.distance_squared_to(_last_light_cull_pos) < 1.0
	):
		return
	_last_light_cull_hero = hero_i
	_last_light_cull_bid = cur_bid
	_last_light_cull_cm = cur_cm
	_last_light_cull_pos = cam_pos

	var cull_r: float = 16.0 if not cur_bid.is_empty() else (45.0 if is_hero else 24.0)
	var cull_r2: float = cull_r * cull_r

	var top_i0: int = -1
	var top_i1: int = -1
	var top_i2: int = -1
	var top_i3: int = -1
	var top_d0: float = cull_r2
	var top_d1: float = cull_r2
	var top_d2: float = cull_r2
	var top_d3: float = cull_r2

	for i: int in range(_sc._ext_terrain_lights.size()):
		var t_entry: Dictionary = _sc._ext_terrain_lights[i]
		var tol: OmniLight3D = t_entry["light"] as OmniLight3D
		if tol == null or not is_instance_valid(tol):
			continue
		var d2: float = cam_pos.distance_squared_to(t_entry["pos"] as Vector3)
		if d2 > cull_r2:
			continue
		if d2 < top_d0:
			top_i3 = top_i2; top_d3 = top_d2
			top_i2 = top_i1; top_d2 = top_d1
			top_i1 = top_i0; top_d1 = top_d0
			top_i0 = i; top_d0 = d2
		elif d2 < top_d1:
			top_i3 = top_i2; top_d3 = top_d2
			top_i2 = top_i1; top_d2 = top_d1
			top_i1 = i; top_d1 = d2
		elif d2 < top_d2:
			top_i3 = top_i2; top_d3 = top_d2
			top_i2 = i; top_d2 = d2
		elif d2 < top_d3:
			top_i3 = i; top_d3 = d2

	for i: int in range(_sc._ext_terrain_lights.size()):
		var t_entry: Dictionary = _sc._ext_terrain_lights[i]
		var tol: OmniLight3D = t_entry["light"] as OmniLight3D
		if tol == null or not is_instance_valid(tol):
			continue
		var want_on: int = 1 if (i == top_i0 or i == top_i1 or i == top_i2 or i == top_i3) else 0
		if int(t_entry["last_on"]) != want_on:
			t_entry["last_on"] = want_on
			tol.visible = (want_on == 1)

func _find_zone_node(names: Array) -> Node3D:
	if _sc._exterior_root == null or not is_instance_valid(_sc._exterior_root):
		return null
	if not names.is_empty():
		var ckey: String = str(names[0])
		if _zone_node_cache.has(ckey):
			var cached_v: Variant = _zone_node_cache[ckey]
			if is_instance_valid(cached_v) and cached_v is Node3D and not (cached_v as Node3D).is_queued_for_deletion():
				return cached_v as Node3D
			_zone_node_cache.erase(ckey)
		if ckey == "TieredTerrain" and _sc.terrain_builder != null and is_instance_valid(_sc.terrain_builder):
			var tnode: Variant = _sc.terrain_builder.get("_root")
			if is_instance_valid(tnode) and tnode is Node3D and not (tnode as Node3D).is_queued_for_deletion():
				_zone_node_cache["TieredTerrain"] = tnode
				return tnode as Node3D
	for nm_v: Variant in names:
		var nm: String = str(nm_v)
		var n: Node3D = _sc._exterior_root.get_node_or_null(nm) as Node3D
		if n != null and is_instance_valid(n) and not n.is_queued_for_deletion():
			_zone_node_cache[str(names[0])] = n
			return n
	if not names.is_empty() and str(names[0]) == "WorldRoads" and _sc.world_roads_builder != null and is_instance_valid(_sc.world_roads_builder):
		var rnode: Variant = _sc.world_roads_builder.get("_roads_root")
		if is_instance_valid(rnode) and rnode is Node3D and not (rnode as Node3D).is_queued_for_deletion():
			_zone_node_cache["WorldRoads"] = rnode
			return rnode as Node3D
	return null


func _sync_r34_exterior_zone_culling(inside_bid: String, _cur_cm: String, cam_pos: Vector3 = Vector3.ZERO, ppos: Vector3 = Vector3.ZERO) -> void:
	if _sc._exterior_root == null or not is_instance_valid(_sc._exterior_root):
		return
	var ppos_use: Vector3 = ppos
	if ppos_use == Vector3.ZERO and _sc.player_ctrl != null and _sc.player_ctrl.player_body != null:
		ppos_use = _sc.player_ctrl.player_body.global_position
	var is_hero: bool = (_sc.hero_cam != null and _sc.hero_cam.current)
	var is_indoor: bool = (not is_hero) and (not inside_bid.is_empty())
	var open_outdoor: bool = (not is_hero) and inside_bid.is_empty()
	var in_south_bay: bool = open_outdoor and (ppos_use.z > 155.0 or cam_pos.z >= 165.0)
	var hide_market: bool = is_indoor or in_south_bay or (open_outdoor and (cam_pos.z <= -135.0 or cam_pos.z >= 150.0 or cam_pos.x <= -155.0 or cam_pos.x >= 175.0))
	var hide_outskirts: bool = is_indoor or in_south_bay or (open_outdoor and (cam_pos.z >= 52.0 or cam_pos.x <= -175.0 or cam_pos.x >= 175.0))
	var hide_sb: bool = is_indoor or (open_outdoor and (cam_pos.z <= -80.0 or cam_pos.x <= -185.0 or cam_pos.x >= 185.0))
	var hide_ch1: bool = is_indoor or in_south_bay or (open_outdoor and (cam_pos.z >= 82.0 or cam_pos.z <= -110.0))
	var hide_roads: bool = is_indoor or in_south_bay or (open_outdoor and (cam_pos.z >= 145.0 or cam_pos.z <= -360.0 or (absf(cam_pos.x) < 75.0 and cam_pos.z >= 88.0)))

	var zn_hm: Node3D = _find_zone_node(["HarborMarket", "R34HarborMarket"])
	if zn_hm != null and zn_hm.visible == hide_market:
		zn_hm.visible = not hide_market
	var zn_osk: Node3D = _find_zone_node(["NorthOutskirts", "R34NorthOutskirts"])
	if zn_osk != null and zn_osk.visible == hide_outskirts:
		zn_osk.visible = not hide_outskirts
	var zn_sb: Node3D = _find_zone_node(["SouthBayArchipelago", "R38SouthBayArchipelago"])
	if zn_sb != null and zn_sb.visible == hide_sb:
		zn_sb.visible = not hide_sb
	var zn_ch1: Node3D = _find_zone_node(["Ch1World"])
	if zn_ch1 != null and zn_ch1.visible == hide_ch1:
		zn_ch1.visible = not hide_ch1
	var zn_roads: Node3D = _find_zone_node(["WorldRoads", "R39WorldRoads"])
	if zn_roads != null and zn_roads.visible == hide_roads:
		zn_roads.visible = not hide_roads

	_sync_south_bay_detail_culling(in_south_bay)


func _set_sb_hidden_node(n: Node3D, hide: bool) -> void:
	if n == null or not is_instance_valid(n):
		return
	if hide:
		if n.visible:
			n.visible = false
			n.set_meta(&"_r41_sb_hid", true)
	elif bool(n.get_meta(&"_r41_sb_hid", false)):
		n.visible = true
		n.remove_meta(&"_r41_sb_hid")


func _sync_south_bay_detail_culling(want_cull: bool) -> void:
	var want_i: int = 1 if want_cull else 0
	if want_i == _r41_sb_cull_active:
		return
	_r41_sb_cull_active = want_i

	# 1. Cull harbor market / street details inside TieredTerrain while keeping crisp skyline walls & towers
	var zn_terr: Node3D = _find_zone_node(["TieredTerrain"])
	if zn_terr != null:
		for sub_nm: String in ["Harbor_WaterwheelFishMarket", "R33_GrassMeadows", "R33_RoadCurbs", "Props_RingStreetlamps", "R33_RetainingWallRelief", "R33_CanalSluiceArch", "XC2_TreasureChests", "XC2_ParkourRoutes"]:
			var sub_n: Node3D = zn_terr.get_node_or_null(sub_nm) as Node3D
			_set_sb_hidden_node(sub_n, want_cull)

	# 2. Cull northern/harbor foliage MultiMeshes while keeping south bay & near-harbor skyline trees
	var zn_fol: Node3D = _find_zone_node(["R33FoliageMultiMeshChunks"])
	if zn_fol != null:
		for ch: Node in zn_fol.get_children():
			if is_instance_valid(ch) and ch is MultiMeshInstance3D:
				var mmi: MultiMeshInstance3D = ch as MultiMeshInstance3D
				if want_cull:
					if mmi.position.z < 118.0 and (mmi.visibility_range_end < 120.0 or mmi.position.z < 75.0):
						_set_sb_hidden_node(mmi, true)
				else:
					_set_sb_hidden_node(mmi, false)

	# 3. Cull distant East/West/North R27 static batch chunks outside South Bay (ciz >= 1), South City (ciz == 0, cix in [-1, 0]), and Windmill (0, -1)
	var zn_chunks: Node3D = _find_zone_node(["R27StaticBatchChunks", "R26StaticBatchChunks"])
	if zn_chunks != null:
		for ch2: Node in zn_chunks.get_children():
			if not is_instance_valid(ch2) or not (ch2 is Node3D):
				continue
			var cn: Node3D = ch2 as Node3D
			if not want_cull:
				_set_sb_hidden_node(cn, false)
				continue
			var parts: PackedStringArray = String(cn.name).split("_")
			if parts.size() >= 4 and parts[0] == "Chunk":
				var cix: int = int(parts[1])
				var ciz: int = int(parts[2])
				var keep_chunk: bool = (ciz >= 1) or (ciz == 0 and cix >= -1 and cix <= 0) or (ciz == -1 and cix == 0)
				_set_sb_hidden_node(cn, not keep_chunk)

	# 4. Cull fine sub-details on distant city buildings while leaving south-facing roof_ceiling_grp & exterior walls crisp
	for bld: Dictionary in _sc._buildings:
		var fc_w: Vector3 = bld.get("floor_center", Vector3.ZERO) as Vector3
		if fc_w.z >= 125.0:
			continue
		var back_of_mtn: bool = (fc_w.z < -45.0)
		for gk: String in ["ext_decor_grp", "rooftop_grp"]:
			_set_sb_hidden_node(bld.get(gk, null) as Node3D, want_cull)
		if back_of_mtn:
			_set_sb_hidden_node(bld.get("roof_ceiling_grp", null) as Node3D, want_cull)
			var wg_v: Variant = bld.get("wall_groups", {})
			if wg_v is Dictionary:
				for wk: Variant in (wg_v as Dictionary).keys():
					var wn_v: Variant = (wg_v as Dictionary)[wk]
					if is_instance_valid(wn_v) and wn_v is Node3D:
						_set_sb_hidden_node(wn_v as Node3D, want_cull)
		var ef_v: Variant = bld.get("ext_floor_groups", {})
		if ef_v is Dictionary:
			for ek: Variant in (ef_v as Dictionary).keys():
				var ev: Variant = (ef_v as Dictionary)[ek]
				if is_instance_valid(ev) and ev is Node3D:
					_set_sb_hidden_node(ev as Node3D, want_cull)
		var occ_v: Variant = bld.get("occluder_nodes", [])
		if occ_v is Array:
			for on_v: Variant in (occ_v as Array):
				if is_instance_valid(on_v) and on_v is Node3D:
					_set_sb_hidden_node(on_v as Node3D, want_cull)
		var doors_v: Variant = bld.get("doors", [])
		if doors_v is Array:
			for dv: Variant in (doors_v as Array):
				if is_instance_valid(dv) and dv is Node3D:
					_set_sb_hidden_node(dv as Node3D, want_cull)
		var wgbf_v: Variant = bld.get("wall_groups_by_floor", {})
		if wgbf_v is Dictionary:
			var hide_all_walls: bool = (fc_w.z < -25.0)
			for wfk: Variant in (wgbf_v as Dictionary).keys():
				if hide_all_walls or int(wfk) < 0:
					var wfd: Variant = (wgbf_v as Dictionary)[wfk]
					if wfd is Dictionary:
						for wsk: Variant in (wfd as Dictionary).keys():
							var wsn: Variant = (wfd as Dictionary)[wsk]
							if is_instance_valid(wsn) and wsn is Node3D:
								_set_sb_hidden_node(wsn as Node3D, want_cull)

func _setup_terrain_occlusion_culling() -> void:
	if _sc._world_root == null or not is_instance_valid(_sc._world_root):
		return
	var vp: Viewport = _sc.get_viewport()
	if vp != null:
		vp.use_occlusion_culling = true
	var occ_root: Node3D = _sc._world_root.get_node_or_null("R33TerrainOccluders") as Node3D
	if occ_root == null:
		occ_root = Node3D.new()
		occ_root.name = "R33TerrainOccluders"
		_sc._world_root.add_child(occ_root)
		for spec: Array in [
			[Vector3(0.0, 9.0, 0.0), Vector3(42.0, 13.0, 42.0)],
			[Vector3(0.0, 3.8, 0.0), Vector3(68.0, 6.4, 68.0)],
		]:
			var oi: OccluderInstance3D = OccluderInstance3D.new()
			var bo: BoxOccluder3D = BoxOccluder3D.new()
			bo.size = spec[1] as Vector3
			oi.occluder = bo
			oi.position = spec[0] as Vector3
			occ_root.add_child(oi)
	if occ_root.get_node_or_null("R34MountainCoreOcc_0") == null:
		for spec_idx: int in range(2):
			var spec: Array = [
				[Vector3(0.0, 11.8, 0.0), Vector3(34.0, 21.6, 34.0)],
				[Vector3(0.0, 4.1, 0.0), Vector3(72.0, 7.6, 50.0)],
			][spec_idx]
			var oi2: OccluderInstance3D = OccluderInstance3D.new()
			oi2.name = "R34MountainCoreOcc_%d" % spec_idx
			var bo2: BoxOccluder3D = BoxOccluder3D.new()
			bo2.size = spec[1] as Vector3
			oi2.occluder = bo2
			oi2.position = spec[0] as Vector3
			occ_root.add_child(oi2)

func _collect_animated_skip_nodes(skip: Dictionary) -> void:
	for b: Dictionary in _sc._buildings:
		for d_v: Variant in (b.get("doors", []) as Array):
			if d_v is Dictionary:
				var dd: Dictionary = d_v as Dictionary
				for dk: String in ["piv_l", "piv_r"]:
					var dn: Variant = dd.get(dk, null)
					if dn is Node and is_instance_valid(dn as Node):
						skip[dn] = true
		# R33: keep occluder_nodes (interior stairs & columns) unbatched so per-node LOS transparency fades smoothly!
		var occ_v: Variant = b.get("occluder_nodes", [])
		if occ_v is Array:
			for on_v: Variant in (occ_v as Array):
				if on_v is Node and is_instance_valid(on_v as Node):
					skip[on_v] = true
	for builder_n: Node in [_sc.mid_builder, _sc.upper_builder, _sc.terrain_builder]:
		if builder_n == null:
			continue
		for prop_k: String in ["_flame_plumes", "_floating_crystals", "_pendulums", "_sway_bells"]:
			var arr_v: Variant = builder_n.get(prop_k)
			if arr_v is Array:
				for item: Variant in (arr_v as Array):
					if item is Dictionary:
						for nk: String in ["node", "pivot"]:
							var nn: Variant = (item as Dictionary).get(nk, null)
							if nn is Node and is_instance_valid(nn as Node):
								skip[nn] = true
	for bld_n: Node in [_sc.harbor_market_builder, _sc.outskirts_builder]:
		if bld_n == null:
			continue
		for single_k: String in ["_farm_windmill_rotor", "_obelisk_crystal"]:
			var sn: Variant = bld_n.get(single_k)
			if sn is Node and is_instance_valid(sn as Node):
				skip[sn] = true
		for prop_k: String in ["_flame_plumes", "_lantern_pivots", "_windmill_rotors", "_pennant_nodes", "_sway_banners", "_water_discs", "_sway_windbells"]:
			var arr_v: Variant = bld_n.get(prop_k)
			if arr_v is Array:
				for item: Variant in (arr_v as Array):
					if item is Node and is_instance_valid(item as Node):
						skip[item] = true
					elif item is Dictionary:
						for nk: String in ["node", "pivot", "rotor"]:
							var nn: Variant = (item as Dictionary).get(nk, null)
							if nn is Node and is_instance_valid(nn as Node):
								skip[nn] = true
	if _sc.outskirts_builder != null:
		for prop_k: String in ["_astrolabe_halos", "_orbiting_shards", "_rune_shards", "_brazier_flames", "_r36_animated_nodes"]:
			var arr_v: Variant = _sc.outskirts_builder.get(prop_k)
			if arr_v is Array:
				for item: Variant in (arr_v as Array):
					if item is Node and is_instance_valid(item as Node):
						skip[item] = true
					elif item is Dictionary:
						var dn: Variant = (item as Dictionary).get("node", null)
						if dn is Node and is_instance_valid(dn as Node):
							skip[dn] = true
		for sk: String in ["_astrolabe_halo", "_astrolabe_outer", "_astrolabe_inner", "_obelisk_diamond"]:
			var sn: Variant = _sc.outskirts_builder.get(sk)
			if sn is Node and is_instance_valid(sn as Node):
				skip[sn] = true
	if _sc.ch1_world_builder == null:
		return
	var rotor_v: Variant = _sc.ch1_world_builder.get("_windmill_rotor")
	if rotor_v is Node and is_instance_valid(rotor_v as Node):
		skip[rotor_v as Node] = true
	for arr_k: String in ["_flame_plumes", "_waystone_crystals"]:
		var arr_v: Variant = _sc.ch1_world_builder.get(arr_k)
		if arr_v is Array:
			for entry_v: Variant in (arr_v as Array):
				if entry_v is Dictionary:
					var nv: Variant = (entry_v as Dictionary).get("node", null)
					if nv is Node and is_instance_valid(nv as Node):
						skip[nv as Node] = true
				elif entry_v is Node and is_instance_valid(entry_v as Node):
					skip[entry_v as Node] = true
	var chest_entries: Variant = _sc.ch1_world_builder.get("_chest_anim_entries")
	if chest_entries is Array:
		for ce_v: Variant in (chest_entries as Array):
			if ce_v is Dictionary:
				var ce: Dictionary = ce_v as Dictionary
				for ck: String in ["lid_pivot", "gem", "gold_interior", "sparkles"]:
					var cn: Variant = ce.get(ck, null)
					if cn is Node and is_instance_valid(cn as Node):
						skip[cn as Node] = true

func _is_r30_foliage_mesh(mi: MeshInstance3D) -> bool:
	if mi == null:
		return false
	const FOL_MATS: Array[String] = [
		"mat_r28_oak_leaves", "mat_r28_oak_core",
		"mat_r28_pine_leaves", "mat_r28_pine_core",
		"mat_r28_cypress_leaves", "mat_r28_cypress_core",
		"mat_r28_shrub_blossoms", "mat_r28_shrub_leaves", "mat_r28_shrub_core",
		"mat_r28_vine_leaf",
	]
	var check_mats: Array[Material] = []
	if mi.material_override != null:
		check_mats.append(mi.material_override)
	if mi.mesh != null:
		for si: int in range(mi.mesh.get_surface_count()):
			var sov: Material = mi.get_surface_override_material(si)
			if sov != null:
				check_mats.append(sov)
			var sm: Material = mi.mesh.surface_get_material(si)
			if sm != null:
				check_mats.append(sm)
	for m: Material in check_mats:
		if m.resource_name in FOL_MATS:
			return true
		if m is ShaderMaterial and (m as ShaderMaterial).shader != null:
			var sp: String = (m as ShaderMaterial).shader.resource_path
			if "r30_foliage_3d" in sp or "r29_foliage_3d" in sp or "r28_foliage_3d" in sp or "r33_grass_blades_3d" in sp or "r34_wheat_blades_3d" in sp or "r34_grass" in sp:
				return true
	return false

func _sync_closed_building_interior_and_light_culling_r33(
	active_bid: String,
	cur_floor_idx: int,
	cam_mode: String,
	cam_pos: Vector3
) -> void:
	var is_hero: bool = (_sc._mode == "capture_showcase") or (_sc.hero_cam != null and _sc.hero_cam.current)
	for bld: Dictionary in _sc._buildings:
		var bid: String = str(bld.get("id", ""))
		var is_in: bool = bool(bld.get("is_inside", false)) or (bid == active_bid)
		var fc_w: Vector3 = bld.get("floor_center", Vector3.ZERO) as Vector3
		var alphas: Dictionary = bld.get("cutaway_alphas", {}) as Dictionary
		var roof_sealed: bool = float(alphas.get("roof_ceiling", 1.0)) >= 0.995
		var door_open_t: float = float(bld.get("door_open_t", 0.0))
		var seal_hide_floors: bool = (
			not is_hero
			and not is_in
			and roof_sealed
			and door_open_t < 0.05
			and ((not active_bid.is_empty()) or cam_pos.distance_to(fc_w) > 14.5)
		)
		var fdict: Variant = bld.get("floor_groups", {})
		if fdict is Dictionary:
			for fk: Variant in (fdict as Dictionary).keys():
				var fg: Node3D = (fdict as Dictionary)[fk] as Node3D
				if fg == null or not is_instance_valid(fg):
					continue
				if seal_hide_floors:
					if fg.visible:
						fg.visible = false
				else:
					var fa: float = float(alphas.get("floor_%d" % int(fk), 1.0))
					var want_v: bool = fa > 0.01
					if fg.visible != want_v:
						fg.visible = want_v

		if not is_hero and not active_bid.is_empty():
			if not is_in:
				var far_other: bool = cam_pos.distance_to(fc_w) > 20.0
				for ol_v: Variant in (bld.get("all_lights", []) as Array):
					var ol: OmniLight3D = ol_v as OmniLight3D
					if ol != null and is_instance_valid(ol) and ol.visible:
						ol.visible = false
				if far_other:
					for pl_v: Variant in (bld.get("porch_lights", []) as Array):
						var pd: Dictionary = pl_v as Dictionary
						var pol: OmniLight3D = pd.get("light", null) as OmniLight3D
						if pol != null and is_instance_valid(pol) and pol.visible:
							pol.visible = false
			elif cam_mode == "free_3d":
				for ol_v2: Variant in (bld.get("all_lights", []) as Array):
					var ol2: OmniLight3D = ol_v2 as OmniLight3D
					if ol2 == null or not is_instance_valid(ol2):
						continue
					var ol_fi: int = int(ol2.get_meta(&"_r32_floor_idx", ol2.get_meta(&"_r33_floor_idx", cur_floor_idx)))
					var ol_nm: String = String(ol2.name)
					if absf(float(ol_fi - cur_floor_idx)) >= 1.0 and not ("Altar" in ol_nm) and not ("Porch" in ol_nm):
						ol2.visible = false

func _sync_closed_building_interior_and_light_culling(
	active_bid: String,
	cur_floor_idx: int,
	cam_mode: String,
	cam_pos: Vector3
) -> void:
	_sync_closed_building_interior_and_light_culling_r33(active_bid, cur_floor_idx, cam_mode, cam_pos)
	var is_hero: bool = (_sc._mode == "capture_showcase") or (_sc.hero_cam != null and _sc.hero_cam.current)
	for bld: Dictionary in _sc._buildings:
		var bid: String = str(bld.get("id", ""))
		var is_in: bool = bool(bld.get("is_inside", false)) or (bid == active_bid)
		var fc_w: Vector3 = bld.get("floor_center", Vector3.ZERO) as Vector3
		var alphas: Dictionary = bld.get("cutaway_alphas", {}) as Dictionary
		var roof_sealed: bool = float(alphas.get("roof_ceiling", 1.0)) >= 0.995
		var door_open_t: float = float(bld.get("door_open_t", 0.0))
		var sealed_closed: bool = (not is_hero) and (not is_in) and roof_sealed and door_open_t < 0.05
		var dist_cam: float = cam_pos.distance_to(fc_w)

		var want_curb_hide: bool = sealed_closed and ((not active_bid.is_empty()) or dist_cam > 14.5)
		if want_curb_hide != bool(bld.get("_r34_curb_hidden", false)):
			bld["_r34_curb_hidden"] = want_curb_hide
			var c_dict: Variant = bld.get("curb_groups", {})
			if c_dict is Dictionary:
				for ck: Variant in (c_dict as Dictionary).keys():
					var cg: Node3D = (c_dict as Dictionary)[ck] as Node3D
					if cg != null and is_instance_valid(cg):
						cg.visible = not want_curb_hide
			var cbf_dict: Variant = bld.get("curb_groups_by_floor", {})
			if cbf_dict is Dictionary:
				for cfk: Variant in (cbf_dict as Dictionary).keys():
					var fd: Variant = (cbf_dict as Dictionary)[cfk]
					if fd is Dictionary:
						for sk: Variant in (fd as Dictionary).keys():
							var cgf: Node3D = (fd as Dictionary)[sk] as Node3D
							if cgf != null and is_instance_valid(cgf):
								cgf.visible = not want_curb_hide

		var want_shadow_off: bool = sealed_closed and ((not active_bid.is_empty()) or dist_cam > 135.0)
		var smeshes: Array[MeshInstance3D] = _ensure_building_shadow_cache(bld)
		if want_shadow_off != bool(bld.get("_r34_shadow_off", false)):
			bld["_r34_shadow_off"] = want_shadow_off
			for mi: MeshInstance3D in smeshes:
				if mi == null or not is_instance_valid(mi):
					continue
				if want_shadow_off:
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				else:
					mi.cast_shadow = int(mi.get_meta(&"_r34_orig_shadow", int(GeometryInstance3D.SHADOW_CASTING_SETTING_ON))) as GeometryInstance3D.ShadowCastingSetting

func _prepare_foliage_no_batch(root: Node) -> void:
	if root == null:
		return
	var r29_fol_sh: Shader = ResourceLoader.load("res://shaders/round29_circular_city/r29_foliage_3d.gdshader") as Shader
	var upgraded_cache: Dictionary = {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D and _is_r30_foliage_mesh(cur as MeshInstance3D):
			var mi: MeshInstance3D = cur as MeshInstance3D
			mi.set_meta(&"_r27_no_batch", true)
			if r29_fol_sh != null and mi.mesh != null:
				for si: int in range(mi.mesh.get_surface_count()):
					var sm: Material = mi.get_surface_override_material(si)
					if sm == null:
						sm = mi.mesh.surface_get_material(si)
					if sm is ShaderMaterial:
						var sh_m: ShaderMaterial = sm as ShaderMaterial
						if sh_m.shader != null and "r28_foliage_3d" in sh_m.shader.resource_path:
							var rid_k: int = sh_m.get_rid().get_id()
							if not upgraded_cache.has(rid_k):
								var dup: ShaderMaterial = sh_m.duplicate() as ShaderMaterial
								dup.shader = r29_fol_sh
								var ns: Variant = dup.get_shader_parameter(&"normal_strength")
								if ns is float or ns is int:
									dup.set_shader_parameter(&"normal_strength", minf(float(ns), 0.50))
								var rb: Variant = dup.get_shader_parameter(&"roughness_base")
								if rb is float or rb is int:
									dup.set_shader_parameter(&"roughness_base", maxf(float(rb), 0.48))
								upgraded_cache[rid_k] = dup
							mi.set_surface_override_material(si, upgraded_cache[rid_k] as Material)

func _batch_static_foliage_to_multimesh(root: Node) -> void:
	if root == null:
		return
	var buckets: Dictionary = {}
	var foliage_cluster_cache: Dictionary = {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		if cur is AnimatableBody3D or cur is GPUParticles3D or cur is MultiMeshInstance3D:
			continue
		if _is_inside_building_subtree(cur):
			continue
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D and not (cur is MultiMeshInstance3D):
			var mi: MeshInstance3D = cur as MeshInstance3D
			if not mi.visible or mi.mesh == null or mi.get_child_count() > 0 or mi.has_meta(&"_r27_batch_mesh"):
				continue
			if not _is_r30_foliage_mesh(mi):
				continue
			var sc: int = mi.mesh.get_surface_count()
			if sc <= 0:
				continue
			var surf_mats: Array[Material] = []
			var sig_parts: Array[String] = []
			for si: int in range(sc):
				var sm: Material = mi.get_surface_override_material(si)
				if sm == null:
					sm = mi.mesh.surface_get_material(si)
				if sm is ShaderMaterial:
					var sh_m: ShaderMaterial = sm as ShaderMaterial
					if sh_m.shader != null and ("r30_foliage_3d" in sh_m.shader.resource_path or "r29_foliage_3d" in sh_m.shader.resource_path or "r28_foliage_3d" in sh_m.shader.resource_path):
						var tex_v: Variant = sh_m.get_shader_parameter(&"albedo_tex")
						var tex_id: int = (tex_v as Resource).get_rid().get_id() if tex_v is Resource else 0
						var t_v: Variant = sh_m.get_shader_parameter(&"tint")
						var t_col: Color = t_v as Color if t_v is Color else Color.WHITE
						var qt: Color = Color(snappedf(t_col.r, 0.20), snappedf(t_col.g, 0.20), snappedf(t_col.b, 0.20), 1.0)
						var f_sig: String = "%d|%d|%.2f,%.2f,%.2f" % [sh_m.shader.get_rid().get_id(), tex_id, qt.r, qt.g, qt.b]
						if not foliage_cluster_cache.has(f_sig):
							var cm: ShaderMaterial = sh_m.duplicate() as ShaderMaterial
							cm.set_shader_parameter(&"tint", qt)
							foliage_cluster_cache[f_sig] = cm
						sm = foliage_cluster_cache[f_sig] as Material
				surf_mats.append(sm)
				sig_parts.append(str(sm.get_rid().get_id()) if sm != null else "0")
			var gp: Vector3 = mi.global_position
			var cx: int = int(floorf(gp.x / 96.0))
			var cz: int = int(floorf(gp.z / 96.0))
			var key: String = "%d|%s|%d|%d|%d" % [mi.mesh.get_rid().get_id(), ",".join(sig_parts), int(mi.cast_shadow), cx, cz]
			if not buckets.has(key):
				buckets[key] = {"base_mesh": mi.mesh, "surf_mats": surf_mats, "mat_ov": mi.material_override, "cast_mode": mi.cast_shadow, "items": []}
			(buckets[key]["items"] as Array).append(mi)

	var mm_root: Node3D = Node3D.new()
	mm_root.name = "R33FoliageMultiMeshChunks"
	root.add_child(mm_root)
	var batch_cnt: int = 0
	var conv_cnt: int = 0
	for k: Variant in buckets.keys():
		var b: Dictionary = buckets[k] as Dictionary
		var items: Array = b["items"] as Array
		if items.size() < 2:
			continue
		var base_mesh: Mesh = b["base_mesh"] as Mesh
		var mm_mesh: Mesh = base_mesh.duplicate() as Mesh
		var surf_mats: Array[Material] = b["surf_mats"] as Array[Material]
		for si: int in range(surf_mats.size()):
			if surf_mats[si] != null:
				mm_mesh.surface_set_material(si, surf_mats[si])
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count = items.size()
		mm.mesh = mm_mesh
		var local_a: AABB = base_mesh.get_aabb()
		var min_v: Vector3 = Vector3(INF, INF, INF)
		var max_v: Vector3 = Vector3(-INF, -INF, -INF)
		var xfs: Array[Transform3D] = []
		var max_h: float = 0.0
		for idx: int in range(items.size()):
			var mi: MeshInstance3D = items[idx] as MeshInstance3D
			var xf: Transform3D = mi.global_transform
			xfs.append(xf)
			var sy: float = absf(xf.basis.get_scale().y)
			max_h = maxf(max_h, local_a.size.y * sy)
			for ix: int in range(2):
				for iy: int in range(2):
					for iz: int in range(2):
						var c: Vector3 = xf * Vector3(
							local_a.position.x + local_a.size.x * float(ix),
							local_a.position.y + local_a.size.y * float(iy),
							local_a.position.z + local_a.size.z * float(iz)
						)
						min_v = Vector3(minf(min_v.x, c.x), minf(min_v.y, c.y), minf(min_v.z, c.z))
						max_v = Vector3(maxf(max_v.x, c.x), maxf(max_v.y, c.y), maxf(max_v.z, c.z))
			var p: Node = mi.get_parent()
			if p != null:
				p.remove_child(mi)
			mi.queue_free()
		var cell_center: Vector3 = (min_v + max_v) * 0.5
		for idx: int in range(xfs.size()):
			var xf2: Transform3D = xfs[idx]
			xf2.origin -= cell_center
			mm.set_instance_transform(idx, xf2)
		var pad: Vector3 = Vector3(3.0, 3.0, 3.0)
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = "R33FoliageMM_%d" % batch_cnt
		mmi.position = cell_center
		mmi.multimesh = mm
		mmi.custom_aabb = AABB((min_v - cell_center) - pad, (max_v - min_v) + pad * 2.0)
		mmi.material_override = b["mat_ov"] as Material
		var is_small_flora: bool = max_h < 2.25
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if is_small_flora else (int(b["cast_mode"]) as GeometryInstance3D.ShadowCastingSetting)
		mmi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		mmi.visibility_range_end = 110.0 if is_small_flora else 155.0
		mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		mm_root.add_child(mmi)
		batch_cnt += 1
		conv_cnt += items.size()
	print("[R33 FOLIAGE_MM] batches=%d converted=%d" % [batch_cnt, conv_cnt])

func _disable_tiny_interior_prop_shadows_in_buildings() -> void:
	for b: Dictionary in _sc._buildings:
		var fdict: Variant = b.get("floor_groups", {})
		if fdict is Dictionary:
			for fk: Variant in (fdict as Dictionary).keys():
				var fg: Node3D = (fdict as Dictionary)[fk] as Node3D
				if fg == null or not is_instance_valid(fg):
					continue
				var stack: Array[Node] = [fg]
				while not stack.is_empty():
					var cur: Node = stack.pop_back() as Node
					for ch: Node in cur.get_children():
						stack.append(ch)
					if cur is MeshInstance3D:
						var mi: MeshInstance3D = cur as MeshInstance3D
						if mi.mesh != null:
							var a: AABB = mi.get_aabb()
							var s: Vector3 = mi.global_transform.basis.get_scale()
							var ext: float = maxf(a.size.x * absf(s.x), maxf(a.size.y * absf(s.y), a.size.z * absf(s.z)))
							if int(fk) >= 1 or ext < 1.65:
								mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var arch_grps: Array[Node3D] = []
		for gk: String in ["roof_ceiling_grp", "rooftop_grp", "ext_decor_grp"]:
			var gn: Node3D = b.get(gk, null) as Node3D
			if gn != null:
				arch_grps.append(gn)
		for dk: String in ["wall_groups", "curb_groups", "ext_floor_groups"]:
			var dv: Variant = b.get(dk, {})
			if dv is Dictionary:
				for vn: Variant in (dv as Dictionary).values():
					if vn is Node3D:
						arch_grps.append(vn as Node3D)
		for nk: String in ["wall_groups_by_floor", "curb_groups_by_floor"]:
			var wgbf: Variant = b.get(nk, {})
			if wgbf is Dictionary:
				for fd: Variant in (wgbf as Dictionary).values():
					if fd is Dictionary:
						for wn: Variant in (fd as Dictionary).values():
							if wn is Node3D:
								arch_grps.append(wn as Node3D)
		for agrp: Node3D in arch_grps:
			if not is_instance_valid(agrp):
				continue
			var is_curb_grp: bool = ("Curb" in String(agrp.name)) or ("RoofCeiling" in String(agrp.name))
			var ast: Array[Node] = [agrp]
			while not ast.is_empty():
				var acur: Node = ast.pop_back() as Node
				for ach: Node in acur.get_children():
					ast.append(ach)
				if acur is MeshInstance3D:
					var ami: MeshInstance3D = acur as MeshInstance3D
					if ami.mesh != null:
						if is_curb_grp:
							ami.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
							continue
						var aa: AABB = ami.get_aabb()
						var asc: Vector3 = ami.global_transform.basis.get_scale()
						var aext: float = maxf(aa.size.x * absf(asc.x), maxf(aa.size.y * absf(asc.y), aa.size.z * absf(asc.z)))
						if aext < 1.50:
							ami.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _batch_per_building_cutaway_groups() -> void:
	var skip: Dictionary = {}
	_collect_animated_skip_nodes(skip)
	var skip_toks: Array[String] = ["DoorLeaf", "Hinge", "Flame", "Crystal", "Bell", "Pendulum", "Glass", "Candle", "Sparkle", "Steam", "Foam", "Water", "PondWater", "PoolWater"]
	var merged_src: int = 0
	var created_batches: int = 0

	for b: Dictionary in _sc._buildings:
		var bid: String = str(b.get("id", ""))
		var grp_list: Array[Node3D] = []
		for gk: String in ["roof_ceiling_grp", "rooftop_grp", "ext_decor_grp"]:
			var gn: Node3D = b.get(gk, null) as Node3D
			if gn != null and is_instance_valid(gn):
				grp_list.append(gn)
		# R33: also batch ext_floor_groups while keeping occluder_nodes & animated nodes unbatched!
		for dict_k: String in ["floor_groups", "wall_groups", "curb_groups", "ext_floor_groups"]:
			var dv: Variant = b.get(dict_k, {})
			if dv is Dictionary:
				for k: Variant in (dv as Dictionary).keys():
					var gn2: Node3D = (dv as Dictionary)[k] as Node3D
					if gn2 != null and is_instance_valid(gn2):
						grp_list.append(gn2)
		for nested_k: String in ["wall_groups_by_floor", "curb_groups_by_floor"]:
			var wgbf_b: Variant = b.get(nested_k, {})
			if wgbf_b is Dictionary:
				for fk_b: Variant in (wgbf_b as Dictionary).keys():
					if nested_k == "curb_groups_by_floor" and int(fk_b) == 0:
						continue
					var fd_b: Variant = (wgbf_b as Dictionary)[fk_b]
					if fd_b is Dictionary:
						for sk_b: Variant in (fd_b as Dictionary).keys():
							var gn3: Node3D = (fd_b as Dictionary)[sk_b] as Node3D
							if gn3 != null and is_instance_valid(gn3):
								grp_list.append(gn3)

		for grp: Node3D in grp_list:
			var items: Array[MeshInstance3D] = []
			var stack: Array[Node] = [grp]
			while not stack.is_empty():
				var cur: Node = stack.pop_back() as Node
				if skip.has(cur) or cur is AnimatableBody3D or cur is GPUParticles3D or cur is MultiMeshInstance3D:
					continue
				if cur != grp and _has_any_token(String(cur.name), skip_toks):
					continue
				for ch: Node in cur.get_children():
					stack.append(ch)
				if cur is MeshInstance3D and not (cur is MultiMeshInstance3D):
					var mi: MeshInstance3D = cur as MeshInstance3D
					if not mi.visible or mi.mesh == null or mi.get_child_count() > 0 or mi.transparency > 0.005:
						continue
					if mi.mesh.get_surface_count() != 1:
						continue
					if _is_r30_foliage_mesh(mi):
						continue
					var mat: Material = mi.material_override if mi.material_override != null else mi.get_surface_override_material(0)
					if mat == null:
						mat = mi.mesh.surface_get_material(0)
					if mat == null:
						continue
					if mat is BaseMaterial3D and (mat as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
						continue
					if mat is ShaderMaterial and (mat as ShaderMaterial).shader != null:
						var sp: String = (mat as ShaderMaterial).shader.resource_path
						if "water" in sp or "waterfall" in sp or "godray" in sp or "foliage" in sp or "glass" in sp:
							continue
					items.append(mi)

			if items.size() >= 2 and _sc.mats != null:
				var res: Dictionary = _sc.mats.consolidate_mesh_list(grp, items, "BldBatch_%s_%s" % [bid, String(grp.name)], 2)
				merged_src += int(res.get("source_meshes", 0))
				created_batches += int(res.get("merged_meshes", 0))
	print("[R41 BLD_BATCH] merged_meshes=%d into_batches=%d" % [merged_src, created_batches])

func _batch_attached_skybridges() -> void:
	var skip_toks: Array[String] = ["DoorLeaf", "Hinge", "Flame", "Crystal", "Bell", "Pendulum", "Glass", "Candle", "Lamp", "Bulb", "Water"]
	for bid: String in _sc._attached_skybridge_nodes.keys():
		for sn_v: Variant in (_sc._attached_skybridge_nodes[bid] as Array):
			var sn: Node3D = sn_v as Node3D
			if sn == null or not is_instance_valid(sn) or sn is MeshInstance3D:
				continue
			var items: Array[MeshInstance3D] = []
			var stack: Array[Node] = [sn]
			while not stack.is_empty():
				var cur: Node = stack.pop_back() as Node
				if cur is AnimatableBody3D or cur is GPUParticles3D or cur is MultiMeshInstance3D:
					continue
				if cur != sn and _has_any_token(String(cur.name), skip_toks):
					continue
				for ch: Node in cur.get_children():
					stack.append(ch)
				if cur is MeshInstance3D and not (cur is MultiMeshInstance3D):
					var mi: MeshInstance3D = cur as MeshInstance3D
					if not mi.visible or mi.mesh == null or mi.get_child_count() > 0 or mi.transparency > 0.005:
						continue
					if mi.mesh.get_surface_count() != 1:
						continue
					var mat: Material = mi.material_override if mi.material_override != null else mi.get_surface_override_material(0)
					if mat == null:
						mat = mi.mesh.surface_get_material(0)
					if mat == null:
						continue
					items.append(mi)
			if items.size() >= 2 and _sc.mats != null:
				_sc.mats.consolidate_mesh_list(sn, items, "SkyBridgeBatch_%s" % String(sn.name), 2)

static func _clip_poly2d_tri(poly: Array[Vector2], b0: Vector2, b1: Vector2, b2: Vector2) -> Array[Vector2]:
	var b_pts: Array[Vector2] = [b0, b1, b2]
	if (b1 - b0).cross(b2 - b0) < 0.0:
		b_pts = [b0, b2, b1]
	var cur: Array[Vector2] = poly
	for ei: int in range(3):
		if cur.size() < 3:
			return []
		var e0: Vector2 = b_pts[ei]
		var e1: Vector2 = b_pts[(ei + 1) % 3]
		var edge: Vector2 = e1 - e0
		var next: Array[Vector2] = []
		for j: int in range(cur.size()):
			var s_pt: Vector2 = cur[j]
			var e_pt: Vector2 = cur[(j + 1) % cur.size()]
			var s_in: bool = edge.cross(s_pt - e0) >= -1e-6
			var e_in: bool = edge.cross(e_pt - e0) >= -1e-6
			if e_in:
				if not s_in:
					var d1: Vector2 = e_pt - s_pt
					var denom: float = d1.cross(edge)
					if absf(denom) > 1e-8:
						next.append(s_pt + d1 * ((e0 - s_pt).cross(edge) / denom))
				next.append(e_pt)
			elif s_in:
				var d1: Vector2 = e_pt - s_pt
				var denom: float = d1.cross(edge)
				if absf(denom) > 1e-8:
					next.append(s_pt + d1 * ((e0 - s_pt).cross(edge) / denom))
		cur = next
	return cur

static func _clip_poly_coplanar_band(poly: Array[Vector2], nu: float, nv: float, nd: float, d_a: float, d_b: float, tol: float) -> Array[Vector2]:
	if absf(nd) < 0.001 or poly.size() < 3:
		return []
	var cur: Array[Vector2] = poly
	for sgn: float in [-1.0, 1.0]:
		var next_poly: Array[Vector2] = []
		for i: int in range(cur.size()):
			var a: Vector2 = cur[i]
			var b: Vector2 = cur[(i + 1) % cur.size()]
			var sa: float = ((d_b - a.x * nu - a.y * nv) / nd) - d_a
			var sb: float = ((d_b - b.x * nu - b.y * nv) / nd) - d_a
			var fa: float = (tol - sa) if sgn > 0.0 else (sa + tol)
			var fb: float = (tol - sb) if sgn > 0.0 else (sb + tol)
			if fa >= 0.0:
				next_poly.append(a)
				if fb < 0.0:
					var denom: float = fa - fb
					var t: float = clampf(fa / denom, 0.0, 1.0) if absf(denom) > 1e-9 else 0.5
					next_poly.append(a.lerp(b, t))
			elif fb >= 0.0:
				var denom2: float = fa - fb
				var t2: float = clampf(fa / denom2, 0.0, 1.0) if absf(denom2) > 1e-9 else 0.5
				next_poly.append(a.lerp(b, t2))
		cur = next_poly
		if cur.size() < 3:
			return []
	return cur

static func _aabb_intersects_obb(box: AABB, obb_xf: Transform3D, half: Vector3) -> bool:
	var a_c: Vector3 = box.get_center()
	var a_e: Vector3 = box.size * 0.5
	var b_c: Vector3 = obb_xf.origin
	var bx: Vector3 = obb_xf.basis.x
	var by: Vector3 = obb_xf.basis.y
	var bz: Vector3 = obb_xf.basis.z
	var b_e: Vector3 = Vector3(half.x * bx.length(), half.y * by.length(), half.z * bz.length())
	var u0: Vector3 = bx.normalized() if bx.length_squared() > 1e-8 else Vector3.RIGHT
	var u1: Vector3 = by.normalized() if by.length_squared() > 1e-8 else Vector3.UP
	var u2: Vector3 = bz.normalized() if bz.length_squared() > 1e-8 else Vector3.BACK
	var a_axes: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	var b_axes: Array[Vector3] = [u0, u1, u2]
	var t_vec: Vector3 = b_c - a_c
	var axes: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK, u0, u1, u2]
	for ai: int in range(3):
		for bi: int in range(3):
			var c_ax: Vector3 = a_axes[ai].cross(b_axes[bi])
			if c_ax.length_squared() > 1e-8:
				axes.append(c_ax.normalized())
	for L: Vector3 in axes:
		var ra: float = a_e.x * absf(L.x) + a_e.y * absf(L.y) + a_e.z * absf(L.z)
		var rb: float = b_e.x * absf(u0.dot(L)) + b_e.y * absf(u1.dot(L)) + b_e.z * absf(u2.dot(L))
		if absf(t_vec.dot(L)) > ra + rb + 1e-4:
			return false
	return true

func _extract_world_tris(mi: MeshInstance3D) -> Array[Dictionary]:
	var tris: Array[Dictionary] = []
	if mi == null or mi.mesh == null:
		return tris
	var xf: Transform3D = mi.global_transform
	var nxf: Basis = xf.basis.inverse().transposed()
	for si: int in range(mi.mesh.get_surface_count()):
		var arr: Array = mi.mesh.surface_get_arrays(si)
		if arr.is_empty() or not (arr[Mesh.ARRAY_VERTEX] is PackedVector3Array):
			continue
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] as PackedVector3Array if arr[Mesh.ARRAY_NORMAL] is PackedVector3Array else PackedVector3Array()
		var idxs: PackedInt32Array = arr[Mesh.ARRAY_INDEX] as PackedInt32Array if arr[Mesh.ARRAY_INDEX] is PackedInt32Array else PackedInt32Array()
		var tc: int = (idxs.size() / 3) if not idxs.is_empty() else (verts.size() / 3)
		for ti: int in range(tc):
			var i0: int = idxs[ti * 3] if not idxs.is_empty() else ti * 3
			var i1: int = idxs[ti * 3 + 1] if not idxs.is_empty() else ti * 3 + 1
			var i2: int = idxs[ti * 3 + 2] if not idxs.is_empty() else ti * 3 + 2
			var p0: Vector3 = xf * verts[i0]
			var p1: Vector3 = xf * verts[i1]
			var p2: Vector3 = xf * verts[i2]
			var cr: Vector3 = (p1 - p0).cross(p2 - p0)
			var area2: float = cr.length()
			if area2 < 0.002:
				continue
			var n: Vector3 = cr / area2
			if i0 < norms.size():
				var vn: Vector3 = (nxf * norms[i0]).normalized()
				if vn.length_squared() > 0.1 and n.dot(vn) < 0.0:
					n = -n
			var min_v: Vector3 = Vector3(minf(p0.x, minf(p1.x, p2.x)), minf(p0.y, minf(p1.y, p2.y)), minf(p0.z, minf(p1.z, p2.z)))
			var max_v: Vector3 = Vector3(maxf(p0.x, maxf(p1.x, p2.x)), maxf(p0.y, maxf(p1.y, p2.y)), maxf(p0.z, maxf(p1.z, p2.z)))
			tris.append({"p0": p0, "p1": p1, "p2": p2, "n": n, "d": n.dot(p0), "aabb": AABB(min_v, max_v - min_v)})
	return tris

static func _tri_intersects_aabb(p0: Vector3, p1: Vector3, p2: Vector3, box: AABB) -> bool:
	var tmin: Vector3 = p0.min(p1).min(p2)
	var tmax: Vector3 = p0.max(p1).max(p2)
	if not box.intersects(AABB(tmin, tmax - tmin)):
		return false
	var c: Vector3 = box.get_center()
	var e: Vector3 = box.size * 0.5
	var v0: Vector3 = p0 - c
	var v1: Vector3 = p1 - c
	var v2: Vector3 = p2 - c
	var f0: Vector3 = v1 - v0
	var f1: Vector3 = v2 - v1
	var f2: Vector3 = v0 - v2
	var edges: Array[Vector3] = [f0, f1, f2]
	var axes: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	for fi: int in range(3):
		var f: Vector3 = edges[fi]
		for ai: int in range(3):
			var a: Vector3 = axes[ai].cross(f)
			if a.length_squared() < 1e-10:
				continue
			var q0: float = v0.dot(a)
			var q1: float = v1.dot(a)
			var q2: float = v2.dot(a)
			var r: float = e.x * absf(a.x) + e.y * absf(a.y) + e.z * absf(a.z)
			if maxf(-maxf(q0, maxf(q1, q2)), minf(q0, minf(q1, q2))) > r:
				return false
	var n: Vector3 = f0.cross(f1)
	if n.length_squared() >= 1e-10:
		var nr: float = e.x * absf(n.x) + e.y * absf(n.y) + e.z * absf(n.z)
		if absf(n.dot(v0)) > nr:
			return false
	return true

static func _poly2d_area_and_span(poly: Array[Vector2]) -> Vector3:
	if poly.size() < 3:
		return Vector3.ZERO
	var a2: float = 0.0
	var min_u: float = INF
	var min_v: float = INF
	var max_u: float = -INF
	var max_v: float = -INF
	var n: int = poly.size()
	for i: int in range(n):
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % n]
		a2 += a.x * b.y - b.x * a.y
		min_u = minf(min_u, a.x)
		min_v = minf(min_v, a.y)
		max_u = maxf(max_u, a.x)
		max_v = maxf(max_v, a.y)
	return Vector3(absf(a2) * 0.5, max_u - min_u, max_v - min_v)

func _world_aabb_of_mesh(mi: MeshInstance3D) -> AABB:
	var local_a: AABB = mi.mesh.get_aabb()
	var xf: Transform3D = mi.global_transform
	var min_v: Vector3 = Vector3(INF, INF, INF)
	var max_v: Vector3 = Vector3(-INF, -INF, -INF)
	for ix: int in range(2):
		for iy: int in range(2):
			for iz: int in range(2):
				var c: Vector3 = xf * Vector3(
					local_a.position.x + local_a.size.x * float(ix),
					local_a.position.y + local_a.size.y * float(iy),
					local_a.position.z + local_a.size.z * float(iz)
				)
				min_v = Vector3(minf(min_v.x, c.x), minf(min_v.y, c.y), minf(min_v.z, c.z))
				max_v = Vector3(maxf(max_v.x, c.x), maxf(max_v.y, c.y), maxf(max_v.z, c.z))
	return AABB(min_v, max_v - min_v)

func _world_aabb_of_shape(cs: CollisionShape3D) -> AABB:
	if cs == null or cs.shape == null:
		return AABB()
	var half: Vector3 = Vector3(0.4, 0.4, 0.4)
	var sh: Shape3D = cs.shape
	if sh is BoxShape3D:
		half = (sh as BoxShape3D).size * 0.5
	elif sh is CylinderShape3D:
		var cy: CylinderShape3D = sh as CylinderShape3D
		half = Vector3(cy.radius, cy.height * 0.5, cy.radius)
	elif sh is CapsuleShape3D:
		var cp: CapsuleShape3D = sh as CapsuleShape3D
		half = Vector3(cp.radius, cp.height * 0.5, cp.radius)
	elif sh is SphereShape3D:
		var sp: SphereShape3D = sh as SphereShape3D
		half = Vector3(sp.radius, sp.radius, sp.radius)
	var xf: Transform3D = cs.global_transform
	var min_v: Vector3 = Vector3(INF, INF, INF)
	var max_v: Vector3 = Vector3(-INF, -INF, -INF)
	for ix: float in [-1.0, 1.0]:
		for iy: float in [-1.0, 1.0]:
			for iz: float in [-1.0, 1.0]:
				var c: Vector3 = xf * Vector3(half.x * ix, half.y * iy, half.z * iz)
				min_v = Vector3(minf(min_v.x, c.x), minf(min_v.y, c.y), minf(min_v.z, c.z))
				max_v = Vector3(maxf(max_v.x, c.x), maxf(max_v.y, c.y), maxf(max_v.z, c.z))
	return AABB(min_v, max_v - min_v)

func _enforce_zero_dither_culling(root: Node) -> void:
	if root == null:
		return
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur is GeometryInstance3D:
			var gi: GeometryInstance3D = cur as GeometryInstance3D
			gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			if gi.visibility_range_end < 0.0:
				gi.visibility_range_end = 0.0
			gi.visibility_range_end_margin = 0.0
			gi.visibility_range_begin = 0.0
			gi.visibility_range_begin_margin = 0.0


func _optimize_small_shadow_casters(root: Node, pre_flush: bool = false) -> void:
	if root == null:
		return
	var skip_root_toks: Array[String] = ["Player", "Companion", "Monster", "NPC", "Boss", "Party", "Actors", "Sunbeam", "GodRay", "Water", "Waterfall", "Terrain", "Sea", "Ground"]
	var keep_shadow_toks: Array[String] = ["Bell", "Chest", "Waystone", "Altar", "Stele", "Door", "Gate", "Wall", "Roof", "Pillar", "Bridge", "Stair", "Boulder", "Tree", "Lighthouse", "Windmill"]
	var opt_shadows: int = 0
	var opt_vis: int = 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		var nm: String = String(cur.name)
		if _has_any_token(nm, skip_root_toks):
			continue
		for ch: Node in cur.get_children():
			stack.append(ch)
		if not (cur is MeshInstance3D) or (cur is MultiMeshInstance3D):
			continue
		var mi: MeshInstance3D = cur as MeshInstance3D
		if not mi.visible or mi.mesh == null:
			continue
		if nm.begins_with("Chunk_") or nm.begins_with("BldBatch_") or nm.begins_with("SkyBridgeBatch_") or "_Merged_" in nm:
			continue
		var a: AABB = mi.get_aabb()
		var sc: Vector3 = mi.global_transform.basis.get_scale()
		var ext: float = maxf(a.size.x * absf(sc.x), maxf(a.size.y * absf(sc.y), a.size.z * absf(sc.z)))
		if ext <= 0.01 or ext >= 1.85:
			continue
		if ext < 1.35 and not _has_any_token(nm, keep_shadow_toks):
			if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				opt_shadows += 1
		if not pre_flush and mi.visibility_range_end <= 0.0 and mi.get_child_count() == 0 and not _has_any_token(nm, ["Flame", "Beacon", "Orb", "Crystal", "Seal", "Lantern", "Lamp", "Waystone", "Chest", "Altar", "Stele", "Banner", "Flag", "Sail", "Bridge"]):
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			mi.visibility_range_end = 95.0
			opt_vis += 1
	print("[R41 OPT_SMALL pre=%s] shadows_off=%d vis_culled=%d" % [str(pre_flush), opt_shadows, opt_vis])

func _disable_multimesh_interp(root: Node) -> void:
	if root == null:
		return
	if root is MultiMeshInstance3D:
		root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for ch: Node in root.get_children():
		_disable_multimesh_interp(ch)

func _strengthen_actor_contact_shadows(actors_root: Node) -> void:
	if actors_root == null:
		return
	var sz: int = 64
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz - 1) * 0.5
	for y: int in range(sz):
		for x: int in range(sz):
			var dx: float = (float(x) - half) / half
			var dy: float = (float(y) - half) / half
			var r: float = sqrt(dx * dx + dy * dy)
			var a: float = clampf(1.0 - smoothstep(0.24, 0.94, r), 0.0, 1.0)
			img.set_pixel(x, y, Color(0.06, 0.04, 0.02, a * 0.44))
	var shadow_tex: ImageTexture = ImageTexture.create_from_image(img)
	var shadow_mat: StandardMaterial3D = StandardMaterial3D.new()
	shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	shadow_mat.albedo_texture = shadow_tex
	shadow_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR

	var human_disc: PlaneMesh = PlaneMesh.new()
	human_disc.size = Vector2(1.16, 1.16)
	var pigeon_disc: PlaneMesh = PlaneMesh.new()
	pigeon_disc.size = Vector2(0.46, 0.46)

	var stack: Array[Node] = [actors_root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D and cur.name == "ContactShadowDisc":
			var parent_n: Node = cur.get_parent()
			if parent_n != null and (parent_n is BattleSpriteActor or parent_n.has_method("apply_r39_contact_shadow")):
				continue
			var disc: MeshInstance3D = cur as MeshInstance3D
			var is_small: bool = (disc.mesh is PlaneMesh and (disc.mesh as PlaneMesh).size.x < 0.6)
			disc.mesh = pigeon_disc if is_small else human_disc
			disc.material_override = shadow_mat
			disc.position = Vector3(0.0, 0.015, 0.0)

func _ensure_building_shadow_cache(bld: Dictionary) -> Array[MeshInstance3D]:
	if bld.has("_r34_shadow_meshes"):
		return bld["_r34_shadow_meshes"] as Array[MeshInstance3D]
	var arr: Array[MeshInstance3D] = []
	var br: Node3D = bld.get("root", null) as Node3D
	if br != null and is_instance_valid(br):
		var stack: Array[Node] = [br]
		while not stack.is_empty():
			var cur: Node = stack.pop_back() as Node
			for ch: Node in cur.get_children():
				stack.append(ch)
			if cur is MeshInstance3D:
				var mi: MeshInstance3D = cur as MeshInstance3D
				if not mi.has_meta(&"_r34_orig_shadow"):
					mi.set_meta(&"_r34_orig_shadow", int(mi.cast_shadow))
				arr.append(mi)
	bld["_r34_shadow_meshes"] = arr
	bld["_r34_shadow_off"] = false
	bld["_r34_curb_hidden"] = false
	return arr

func _has_any_token(txt: String, toks: Array) -> bool:
	for tok: Variant in toks:
		if String(tok) in txt:
			return true
	return false

func _is_inside_building_subtree(node: Node) -> bool:
	for b: Dictionary in _sc._buildings:
		var br: Node = b.get("root", null) as Node
		if br != null and (br == node or br.is_ancestor_of(node)):
			return true
	return false

func _resolve_building_for_node(node: Node) -> Dictionary:
	for b: Dictionary in _sc._buildings:
		var br: Node = b.get("root", null) as Node
		if br != null and (br == node or br.is_ancestor_of(node)):
			return b
	return {}

func _collect_unique_materials(root: Node, seen: Dictionary, out_mats: Array[Material], max_count: int) -> void:
	if root == null or out_mats.size() >= max_count:
		return
	var stack: Array[Node] = [root]
	while not stack.is_empty() and out_mats.size() < max_count:
		var cur: Node = stack.pop_back() as Node
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D and not (cur is MultiMeshInstance3D):
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.material_override != null:
				var m_ov: Material = mi.material_override
				if not seen.has(m_ov.get_rid().get_id()):
					seen[m_ov.get_rid().get_id()] = true
					out_mats.append(m_ov)
			if mi.mesh != null:
				for si: int in range(mi.mesh.get_surface_count()):
					var m_s: Material = mi.get_surface_override_material(si)
					if m_s == null:
						m_s = mi.mesh.surface_get_material(si)
					if m_s != null and not seen.has(m_s.get_rid().get_id()):
						seen[m_s.get_rid().get_id()] = true
						out_mats.append(m_s)
						if out_mats.size() >= max_count:
							break

func _collect_unique_vfx_pipeline_materials(root: Node, out_mats: Array[Material]) -> void:
	if root == null:
		return
	var seen_sigs: Dictionary = {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D and not (cur is MultiMeshInstance3D):
			var mi: MeshInstance3D = cur as MeshInstance3D
			var cands: Array[Material] = []
			if mi.material_override != null:
				cands.append(mi.material_override)
			if mi.mesh != null:
				for si: int in range(mi.mesh.get_surface_count()):
					var m_s: Material = mi.get_surface_override_material(si)
					if m_s == null:
						m_s = mi.mesh.surface_get_material(si)
					if m_s != null:
						cands.append(m_s)
			for m_cand: Material in cands:
				var sig: String = ""
				if m_cand is StandardMaterial3D:
					var sm: StandardMaterial3D = m_cand as StandardMaterial3D
					sig = "STD:%d|%d|%d|%d|%d|%d|%d|%d|%d" % [
						int(sm.blend_mode),
						sm.render_priority,
						int(sm.shading_mode),
						int(sm.transparency),
						int(sm.cull_mode),
						int(sm.depth_draw_mode),
						1 if sm.no_depth_test else 0,
						1 if sm.emission_enabled else 0,
						1 if sm.albedo_texture != null else 0,
					]
				elif m_cand is ShaderMaterial:
					var shm: ShaderMaterial = m_cand as ShaderMaterial
					var sid: int = shm.shader.get_rid().get_id() if shm.shader != null else shm.get_rid().get_id()
					sig = "SHM:%d|%d" % [sid, shm.render_priority]
				else:
					sig = "MAT:%d" % m_cand.get_rid().get_id()
				if not seen_sigs.has(sig):
					seen_sigs[sig] = true
					out_mats.append(m_cand)

func _collect_gpu_particle_emitters(root: Node, out_ps: Array[GPUParticles3D]) -> void:
	if root == null:
		return
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur is GPUParticles3D:
			out_ps.append(cur as GPUParticles3D)
