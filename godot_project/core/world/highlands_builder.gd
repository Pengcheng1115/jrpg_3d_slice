extends Node
class_name HighlandsBuilder

## North Outskirts & Emerald Highlands World Builder (`z = -91.5..-458m`).
## Flattened from 3-layer R34OutskirtsBuilder -> R36OutskirtsBuilder -> R37HighlandsBuilder.
## - Cross-Sea Bridge (`z = -91.5..-153.8m`) & Zones 1..5 (Waystation, Wheat Terraces,
##   Brook/Vista, Zone 4 Ancient Ruins Boss Arena + Astrolabe, North Pass).
## - R36 CC0 PBR surface upgrade, chamfered road/plaza skirts, grass/clover/pebble scatter,
##   octagonal braziers & northern skyline framing.
## - Zones 6..9 (`z = -290..-458m`, `Y = 11.4..26.0m`): Canyon Gate & Outpost, Emerald
##   Waterfall & Pool, Flower Terraces & Windmill, Cloudcliff Sacred Windbell Altar,
##   plus all 11 treasure chests (`r34_chest_01..03`, `r37_chest_01..08`), NPCs & anchors.

const _Props3D := preload("res://core/world/prop_3d_library.gd")
const _Trees3D := preload("res://core/world/tree_3d_library.gd")
const _Kit30 := preload("res://core/world/building_kit_r30.gd")
const _OutskirtsHelper := preload("res://core/world/highlands_outskirts.gd")
const _FoliageHelper := preload("res://core/world/highlands_foliage.gd")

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

const R36_SKIRT_SLOPE_DY: float = 0.075
const R36_PATCH_TOP_OFF: float = 0.022
const R36_PATCH_BOT_OFF: float = -0.055

const H_BASE_Y: float = 14.00
const H_POOL_BED_Y: float = 9.80
const H_WATER_Y: float = 11.40
const H_PAVILION_Y: float = 12.60
const H_T1_Y: float = 14.00
const H_T2_Y: float = 17.50
const H_T3_Y: float = 21.00
const H_Z9_MID_Y: float = 22.00
const H_Z9_ALTAR_Y: float = 26.00
const H_CLIFF_TOP_Y: float = 29.00
const H_FOUNDATION_Y: float = 0.00

var _world_root: Node3D = null
var _root: Node3D = null
var _mats: Materials = null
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

var _astrolabe_outer: MeshInstance3D = null
var _astrolabe_inner: MeshInstance3D = null
var _rune_shards: Array[Dictionary] = []
var _clover_tuft_count: int = 0
var _ruin_brazier_count: int = 0
var _ruin_moss_count: int = 0
var _fallen_column_count: int = 0
var _road_edge_skirt_count: int = 0
var _r36_pbr_upgraded_count: int = 0

var _highland_windmill_rotor: Node3D = null
var _sacred_windbell_pivot: Node3D = null
var _r37_foliage_chunks: Array[MultiMeshInstance3D] = []
var _r37_foliage_visible: bool = true
var _r37_amber_flower_count: int = 0
var _r37_sky_flower_count: int = 0
var _r37_grass_count: int = 0
var _r37_chest_count: int = 0
var _r37_tree_count: int = 0
var _r41_terrain_sh: Shader = null
var _r41_terrain_mats: Dictionary = {}

var _outskirts: RefCounted = null
var _foliage: RefCounted = null


func _ensure_helpers() -> void:
	if _outskirts == null:
		_outskirts = _OutskirtsHelper.new(self)
	if _foliage == null:
		_foliage = _FoliageHelper.new(self)


func setup(world_root: Node3D, mats: Materials, contract: Dictionary) -> void:
	_world_root = world_root
	_mats = mats
	_contract = contract
	_ensure_helpers()
	_clear_state()


func build_all() -> void:
	if _world_root == null or _mats == null:
		return
	_ensure_helpers()
	_clear_state()
	_r41_terrain_mats.clear()
	_root = Node3D.new()
	_root.name = "R34NorthOutskirts"
	_world_root.add_child(_root)
	_r29_foliage_sh = ResourceLoader.load("res://shaders/round29_circular_city/r29_foliage_3d.gdshader") as Shader
	_r41_terrain_sh = ResourceLoader.load("res://shaders/round41/r41_wilderness_terrain_blend.gdshader") as Shader
	_outskirts._build_cross_sea_bridge()
	_outskirts._build_mainland_plateaus_and_coast()
	_outskirts._build_zone1_caravan_waystation()
	_outskirts._build_zone2_wheat_terraces_and_mill()
	_outskirts._build_zone3_brook_woods_and_vista()
	_outskirts._build_zone4_ancient_ruins()
	_outskirts._build_zone5_north_pass_and_perimeters()
	_foliage._build_outskirts_foliage_and_trees()
	_outskirts._build_outskirts_treasure_chests()
	_outskirts._register_outskirts_npcs_and_interactions()
	_outskirts._upgrade_r34_outskirts_materials()
	_outskirts._upgrade_r36_highway_lantern_lights()
	_foliage._build_r36_road_and_plaza_edge_transitions()
	_outskirts._upgrade_r36_zone4_boss_arena()
	_foliage._build_r36_northern_skyline_framing()
	_open_r34_north_pass_for_highlands()
	_build_r37_highlands_terrain()
	_build_r37_zone6_canyon_gate_and_outpost()
	_build_r37_zone7_emerald_waterfall_and_pavilion()
	_build_r37_zone8_flower_terraces_and_windmill()
	_build_r37_zone9_cloudcliff_windbell_altar()
	_foliage._build_r37_perimeters_and_trees()
	_foliage._build_r37_windbell_flower_multimesh()
	_build_r37_treasure_chests_and_anchors()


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


	_astrolabe_outer = null
	_astrolabe_inner = null
	_rune_shards.clear()
	_clover_tuft_count = 0
	_ruin_brazier_count = 0
	_ruin_moss_count = 0
	_fallen_column_count = 0
	_road_edge_skirt_count = 0
	_r36_pbr_upgraded_count = 0
	_highland_windmill_rotor = null
	_sacred_windbell_pivot = null
	_r37_foliage_chunks.clear()
	_r37_foliage_visible = true
	_r37_amber_flower_count = 0
	_r37_sky_flower_count = 0
	_r37_grass_count = 0
	_r37_chest_count = 0
	_r37_tree_count = 0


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
	if _highland_windmill_rotor != null and is_instance_valid(_highland_windmill_rotor):
		_highland_windmill_rotor.rotate_z(deg_to_rad(-22.0) * step_dt)
	if _sacred_windbell_pivot != null and is_instance_valid(_sacred_windbell_pivot):
		_sacred_windbell_pivot.rotation_degrees.x = sin(_anim_t * 1.45) * 4.5
		_sacred_windbell_pivot.rotation_degrees.z = cos(_anim_t * 1.12) * 2.2


func update_distance_culling(player_pos: Vector3) -> void:
	var want_vis: bool = (player_pos.z <= -35.0)
	if want_vis != _foliage_visible:
		_foliage_visible = want_vis
		for mmi: MultiMeshInstance3D in _foliage_chunks:
			if mmi != null and is_instance_valid(mmi):
				mmi.visible = want_vis
	var want_r37: bool = (player_pos.z <= -205.0)
	if want_r37 != _r37_foliage_visible:
		_r37_foliage_visible = want_r37
		for mmi: MultiMeshInstance3D in _r37_foliage_chunks:
			if mmi != null and is_instance_valid(mmi):
				mmi.visible = want_r37


func sample_ground_y(x: float, z: float) -> float:
	if z >= -290.00:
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

	# Pass Gateway Ramp: z = -290.00 -> -296.00, x in [-5.0, +5.0], Y = 12.50 -> 14.00
	if absf(x) <= 5.00 and z >= -296.00:
		var tg: float = clampf((-290.00 - z) / 6.00, 0.0, 1.0)
		return lerpf(PASS_Y, H_BASE_Y, tg)

	# Zone 9: Cloudcliff Altar (+26.0m), Mid Landing (+22.0m), Lower & Upper Grand Stairs
	if z <= -406.00 and absf(x) <= 38.00:
		return H_Z9_ALTAR_Y
	if z >= -406.00 and z <= -399.00 and absf(x) <= 8.05:
		var tu: float = clampf((-399.00 - z) / 7.00, 0.0, 1.0)
		return lerpf(H_Z9_MID_Y, H_Z9_ALTAR_Y, tu)
	if z >= -399.00 and z <= -394.00 and absf(x) <= 16.00:
		return H_Z9_MID_Y
	if z >= -394.00 and z <= -382.00 and absf(x) <= 8.05:
		var tl: float = clampf((-382.00 - z) / 12.00, 0.0, 1.0)
		return lerpf(H_BASE_Y, H_Z9_MID_Y, tl)

	# Zone 8: Flower Sea Terraces (T1=14.0 -> T2=17.5 -> T3=21.0) + Jumpable Overlook Ledges
	if x >= -83.50 and x <= -75.00 and z >= -346.00 and z <= -338.00:
		return 22.60 if x <= -77.50 else 21.80
	if x >= -48.00 and x <= -38.00 and z >= -370.00 and z <= -362.00:
		var t23: float = clampf((-38.00 - x) / 10.00, 0.0, 1.0)
		return lerpf(H_T2_Y, H_T3_Y, t23)
	if (x <= -48.00 and z >= -406.00 and z <= -360.00) or (x <= -60.00 and z >= -360.00 and z <= -328.00):
		return H_T3_Y
	if x >= -30.00 and x <= -20.00 and z >= -348.00 and z <= -340.00:
		var t12: float = clampf((-20.00 - x) / 10.00, 0.0, 1.0)
		return lerpf(H_T1_Y, H_T2_Y, t12)
	if (x >= -60.00 and x <= -30.00 and z >= -360.00 and z <= -328.00) or (x >= -48.00 and x <= -30.00 and z >= -404.00 and z <= -360.00):
		return H_T2_Y
	if x <= -12.00 and z >= -404.00 and z <= -328.00:
		return H_T1_Y

	# Zone 7: Timber Arch Footbridge, Lakeside Pavilion, Stepping Causeways, Emerald Lakebed & Shoreline
	if x >= 42.40 and x <= 53.60 and z >= -369.60 and z <= -358.40:
		return H_PAVILION_Y + 0.025
	if x >= 30.00 and x <= 42.40 and z >= -366.20 and z <= -361.80:
		var tb: float = clampf((x - 30.00) / 12.40, 0.0, 1.0)
		return H_PAVILION_Y + 0.72 * sin(tb * PI)
	if x >= 22.00 and x <= 30.00 and z >= -366.60 and z <= -361.40:
		var tc: float = clampf((x - 22.00) / 8.00, 0.0, 1.0)
		return lerpf(H_BASE_Y, H_PAVILION_Y, tc)
	if x >= 45.60 and x <= 50.40 and z >= -386.50 and z <= -369.60:
		return lerpf(H_PAVILION_Y, H_BASE_Y, clampf((-369.60 - z) / 16.90, 0.0, 1.0))
	if x >= 32.00 and x <= 44.00 and z >= -334.00 and z <= -328.00:
		var td: float = clampf((-328.00 - z) / 6.00, 0.0, 1.0)
		return lerpf(H_BASE_Y, H_PAVILION_Y, td)
	if x >= 28.00 and x <= 78.00 and z >= -394.00 and z <= -340.00:
		return H_POOL_BED_Y
	if x >= 12.00 and x <= 28.00 and z >= -382.00 and z <= -340.00:
		var ts: float = clampf((x - 16.00) / 12.00, 0.0, 1.0)
		return lerpf(H_BASE_Y, H_PAVILION_Y, ts)
	if x >= 58.00 and x <= 76.00 and z >= -404.00 and z <= -384.00:
		return H_BASE_Y

	# Zone 6 Central Highland Road
	if absf(x) <= 4.20 and z >= -382.00 and z <= -296.00:
		return H_BASE_Y + 0.025
	return H_BASE_Y


func get_outskirts_stats() -> Dictionary:
	var stats: Dictionary = {
		"zones_built": 9,
		"bridge_piers": _bridge_pier_count,
		"wheat_tufts": _wheat_tuft_count,
		"grass_tufts": _grass_tuft_count,
		"flower_tufts": _flower_tuft_count,
		"trees": _tree_count + _r37_tree_count,
		"treasure_chests": _treasure_chests.size(),
		"npcs": _npc_anchors.size(),
		"shops": _shop_anchors.size(),
		"interacts": _interact_anchors.size(),
		"lights": _outskirts_lights.size(),
		"clover_tufts": _clover_tuft_count,
		"ruin_braziers": _ruin_brazier_count,
		"ruin_moss_patches": _ruin_moss_count,
		"fallen_column_drums": _fallen_column_count,
		"road_edge_skirts": _road_edge_skirt_count,
		"r36_pbr_upgraded_meshes": _r36_pbr_upgraded_count,
		"amber_windbell_flowers": _r37_amber_flower_count,
		"sky_windbell_flowers": _r37_sky_flower_count,
		"highland_grass_tufts": _r37_grass_count,
		"highland_trees": _r37_tree_count,
		"highland_chests": _r37_chest_count,
	}
	return stats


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
	_mats.add_world_collider_box(
		parent, "%s_Guard22" % prefix,
		Vector3(mid.x, mid.y + 1.60, mid.z),
		Vector3(maxf(0.2, length + 0.24), 3.20, 0.54),
		yaw, LAYER_GUARDRAIL, true
	)


func _add_guard_line_22(parent: Node3D, prefix: String, p0: Vector3, p1: Vector3) -> void:
	var delta: Vector3 = p1 - p0
	var horiz_len: float = Vector2(delta.x, delta.z).length()
	if horiz_len < 0.05:
		return
	var mid: Vector3 = (p0 + p1) * 0.5
	var yaw: float = rad_to_deg(atan2(-delta.z, delta.x))
	_mats.add_world_collider_box(
		parent, prefix,
		Vector3(mid.x, mid.y + 1.60, mid.z),
		Vector3(horiz_len + 0.28, 3.20 + absf(delta.y), 0.54),
		yaw, LAYER_GUARDRAIL, true
	)


func _add_wilderness_stone_cairn(
	parent: Node3D, cname: String, pos: Vector3, sc: float = 1.0, yaw_deg: float = 0.0, with_post: bool = false
) -> void:
	var g: Node3D = Node3D.new()
	g.name = cname
	g.position = pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	_mats.add_solid_prop_box(g, "CairnBase", Vector3(0.0, 0.19 * sc, 0.0), Vector3(0.86 * sc, 0.38 * sc, 0.78 * sc), Vector3(0.0, 12.0, 0.0), "r36_outskirts_cliff_rock", 1.8, Color(0.92, 0.90, 0.85), LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "CairnMid", Vector3(0.04 * sc, 0.48 * sc, -0.02 * sc), Vector3(0.56 * sc, 0.28 * sc, 0.52 * sc), Vector3(4.0, -22.0, 2.0), "r36_ruins_carved_stone", 1.5, Color(0.95, 0.93, 0.88), LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "CairnCap", Vector3(-0.02 * sc, 0.72 * sc, 0.02 * sc), Vector3(0.32 * sc, 0.22 * sc, 0.30 * sc), Vector3(-3.0, 34.0, 0.0), "curb_stone", 1.2, Color(0.98, 0.96, 0.90), LAYER_SOLID, true).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if with_post:
		_mats.add_solid_cylinder(g, "MilePost", Vector3(0.28 * sc, 0.0, 0.0), 0.09 * sc, 1.52 * sc, "timber_beam_dark", 7, 1.6, Color(0.94, 0.88, 0.78), LAYER_SOLID, true)
		_mats.add_solid_prop_box(g, "MileSign", Vector3(0.52 * sc, 1.26 * sc, 0.0), Vector3(0.62 * sc, 0.20 * sc, 0.08 * sc), Vector3(0.0, -10.0, 0.0), "wood_oak_furniture", 1.2, Color(0.98, 0.90, 0.74), 0, true).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _get_r41_terrain_mat(road_seg_a: Vector4, road_hw: float = 3.8, road_enabled: float = 1.0) -> Material:
	var mkey: String = "%.1f_%.1f_%.1f_%.1f_%.2f_%.1f" % [road_seg_a.x, road_seg_a.y, road_seg_a.z, road_seg_a.w, road_hw, road_enabled]
	if _r41_terrain_mats.has(mkey):
		return _r41_terrain_mats[mkey] as Material
	if _r41_terrain_sh == null:
		return _mats.get_world_mat("r36_outskirts_meadow_grass", Vector2.ONE, Color.WHITE, false, false)
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = _r41_terrain_sh
	var base_p: String = "res://assets/round36_battle_cinema/textures/r36_outskirts_"
	for slot: Array in [["grass", "meadow_grass"], ["dirt", "dirt_edge"], ["gravel", "cobble_road"], ["rock", "cliff_rock"]]:
		var u: String = str(slot[0])
		var f: String = str(slot[1])
		sm.set_shader_parameter("%s_albedo" % u, ResourceLoader.load(base_p + f + ".png") as Texture2D)
		sm.set_shader_parameter("%s_normal" % u, ResourceLoader.load(base_p + f + "_normal.png") as Texture2D)
		sm.set_shader_parameter("%s_rough" % u, ResourceLoader.load(base_p + f + "_rough.png") as Texture2D)
	sm.set_shader_parameter("world_uv_scale", 0.21)
	sm.set_shader_parameter("normal_strength", 0.68)
	sm.set_shader_parameter("specular_strength", 0.07)
	sm.set_shader_parameter("road_segment_a", road_seg_a)
	sm.set_shader_parameter("road_segment_b", road_seg_a)
	sm.set_shader_parameter("road_half_width", road_hw)
	sm.set_shader_parameter("road_shoulder_width", 3.8)
	sm.set_shader_parameter("road_noise_warp", 1.75)
	sm.set_shader_parameter("road_blend_enabled", road_enabled)
	_r41_terrain_mats[mkey] = sm
	return sm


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
	_Props3D.add_3d_lantern(g, _mats, "Lantern3D", Vector3(0.0, 2.38, 0.34), 0.46, 0.56, 1.45, true)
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
			mi.visibility_range_end = 130.0
			mi.visibility_range_end_margin = 8.0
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
						mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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


func _open_r34_north_pass_for_highlands() -> void:
	var z5: Node = _root.get_node_or_null("Zone5_NorthPassAndPerimeters")
	if z5 != null:
		var to_remove: Array[Node] = []
		for ch: Node in z5.get_children():
			var nm: String = String(ch.name)
			if nm.begins_with("NorthPassEndRail") or nm.begins_with("PassBarrierBoulder_"):
				to_remove.append(ch)
		for rm: Node in to_remove:
			z5.remove_child(rm)
			rm.queue_free()

	for ai: int in range(_audit_items.size() - 1, -1, -1):
		var id_s: String = str((_audit_items[ai] as Dictionary).get("id", ""))
		if "passbarrierboulder" in id_s or "pass_barrier_boulder" in id_s or "north_pass_end" in id_s:
			_audit_items.remove_at(ai)

	for ia: Dictionary in _interact_anchors:
		if str(ia.get("id", "")) == "outskirts_north_pass_exit":
			ia["label"] = "[E] 北境石关路标 · 前往风鸣翠谷与云崖高地"
			ia["line"] = "石关前方山道已被打通：顺着这条古驿坡道向北即可无缝步入「风鸣翠谷与云崖高地」，探索双峡哨站、翡翠溪瀑、琥珀花海与山巅风神祭坛！"


func _remap_r37_slab_world_uv(mi: MeshInstance3D, tile_m: float) -> void:
	_outskirts._remap_slab_mesh_world_uv(mi, tile_m)


func _add_r37_box_uv(
	parent: Node3D, node_name: String,
	x0: float, x1: float, z0: float, z1: float, y_bot: float, y_top: float,
	tex_key: String, tile_m: float, tint: Color, col_layer: int, world_uv: bool = true
) -> MeshInstance3D:
	var mi: MeshInstance3D = _add_grounded_box(parent, node_name, x0, x1, z0, z1, y_bot, y_top, tex_key, tile_m, tint, col_layer)
	if world_uv:
		_remap_r37_slab_world_uv(mi, tile_m)
	return mi


func _add_r37_grass_cliff_box(
	parent: Node3D, node_name: String,
	x0: float, x1: float, z0: float, z1: float, y_bot: float, y_top: float,
	tint: Color, col_layer: int = LAYER_WALKABLE, rock_tex: String = "r36_outskirts_cliff_rock"
) -> void:
	# 0.36m walkable grass turf crown + recessed solid cliff-rock retaining body (`0.04m` inset -> 0 ZF, 0 stretched green walls!)
	var turf_bot: float = maxf(y_bot, y_top - 0.36)
	var top_mi: MeshInstance3D = _add_r37_box_uv(parent, node_name, x0, x1, z0, z1, turf_bot, y_top, "r36_outskirts_meadow_grass", 4.4, tint, col_layer, true)
	if top_mi != null:
		_mats.mark_no_batch(top_mi)
		var road_on: float = 1.0 if ("Z6_" in node_name or "LowerFlank" in node_name) else 0.0
		top_mi.material_override = _get_r41_terrain_mat(Vector4(0.0, -296.0, 0.0, -382.0), 4.2, road_on)
	if y_top - y_bot > 0.48 and (x1 - x0) > 0.24 and (z1 - z0) > 0.24:
		_add_r37_box_uv(
			parent, node_name + "_RockMass",
			x0 + 0.04, x1 - 0.04, z0 + 0.04, z1 - 0.04,
			y_bot, y_top - 0.04, rock_tex, 4.6, Color(0.88, 0.89, 0.86), LAYER_SOLID, true
		)


func _add_r37_grass_cliff_sloped_x(
	parent: Node3D, node_name: String,
	x_west: float, x_east: float, z_north: float, z_south: float,
	y_top_w: float, y_top_e: float, y_bot_w: float, y_bot_e: float,
	tex_key: String, tile_m: float, tint: Color, col_layer: int = LAYER_WALKABLE
) -> void:
	var cap_bw: float = maxf(y_bot_w, y_top_w - 0.38)
	var cap_be: float = maxf(y_bot_e, y_top_e - 0.38)
	_add_sloped_x_slab(
		parent, node_name,
		x_west, x_east, z_north, z_south, y_top_w, y_top_e, cap_bw, cap_be,
		tex_key, tile_m, tint, col_layer
	)
	if minf(y_top_w - y_bot_w, y_top_e - y_bot_e) > 0.50:
		_add_sloped_x_slab(
			parent, node_name + "_UnderSlab",
			x_west + 0.04, x_east - 0.04, z_north + 0.04, z_south - 0.04,
			y_top_w - 0.04, y_top_e - 0.04, y_bot_w, y_bot_e,
			"r36_outskirts_cliff_rock", 4.6, Color(0.88, 0.89, 0.86), LAYER_SOLID
		)


# ---------------------------------------------------------------------------
# 2. Disjoint Multi-Tier Highland Terrain (`z = -290.04..-462.0`, 0 Z-fighting!)
# ---------------------------------------------------------------------------


func _build_r37_highlands_terrain() -> void:
	var g: Node3D = _make_group("R37_HighlandsTerrain")

	# Pass Gateway Ramp (`z = -290.04..-296.00`, `x = -4.96..+4.96`, `12.50m -> 14.00m`)
	_add_sloped_z_slab(
		g, "R37_PassGateway_Ramp",
		-4.96, 4.96, -290.04, -296.00, PASS_Y, H_BASE_Y, H_FOUNDATION_Y, H_FOUNDATION_Y,
		"r36_outskirts_cobble_road", 3.8, Color(1.01, 0.99, 0.95), LAYER_WALKABLE
	)
	for sgn_gc: float in [-1.0, 1.0]:
		_add_sloped_z_slab(
			g, "R37_PassGateway_Guardrail_%s" % ("W" if sgn_gc < 0.0 else "E"),
			sgn_gc * 5.20 - 0.20, sgn_gc * 5.20 + 0.20, -290.04, -296.00,
			PASS_Y + 0.85, H_BASE_Y + 0.85, PASS_Y - 0.20, H_BASE_Y - 0.20,
			"r36_ruins_carved_stone", 2.8, Color(0.94, 0.92, 0.87), LAYER_SOLID | LAYER_GUARDRAIL
		)
	# Recessed cobble transition fill at z = -290.02 (y = PASS_Y - 0.025 -> 0 ZF!)
	_add_r37_box_uv(g, "R37_SeamFill_PassJoin", -4.40, 4.40, -290.08, -289.96, PASS_Y - 0.16, PASS_Y - 0.025, "r36_outskirts_cobble_road", 3.8, Color(1.0, 0.98, 0.94), 0, true)

	# Zone 6 Canyon Wing Cliffs (`z = -290.04..-296.00`, clear of central [-5, +5]) + Stepped Canyon Cheek Piers
	for sgn_cw: float in [-1.0, 1.0]:
		var ctag: String = "W" if sgn_cw < 0.0 else "E"
		var cx0: float = -24.00 if sgn_cw < 0.0 else 5.44
		var cx1: float = -5.44 if sgn_cw < 0.0 else 24.00
		_add_r37_box_uv(g, "R37_CanyonPassCliff_%s" % ctag, cx0, cx1, -296.00, -290.04, H_FOUNDATION_Y, 17.60, "r36_outskirts_cliff_rock", 4.6, Color(0.88, 0.87, 0.83), LAYER_SOLID)
		var chx0: float = -6.50 if sgn_cw < 0.0 else 5.44
		var chx1: float = -5.44 if sgn_cw < 0.0 else 6.50
		_add_r37_box_uv(g, "R37_CanyonPassCheek_%s" % ctag, chx0, chx1, -297.60, -296.00, H_BASE_Y - 0.10, 15.80, "r36_outskirts_cliff_rock", 4.2, Color(0.87, 0.87, 0.83), LAYER_SOLID)

	# Zone 6 Valley Floor (`z = -296.04..-328.00`, `x = -24..+24`, Y = 14.0m) + Central Highland Road to Zone 9
	_add_r37_box_uv(g, "R37_Z6_MainRoad_Plaza", -4.20, 4.20, -381.96, -296.04, H_FOUNDATION_Y, H_BASE_Y + 0.025, "r36_outskirts_cobble_road", 3.8, Color(1.01, 0.99, 0.95), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z6_WestMeadow_Ground", -24.00, -4.24, -328.00, -296.04, H_FOUNDATION_Y, H_BASE_Y, Color(0.98, 1.02, 0.94), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z6_EastMeadow_Ground",  4.24,  24.00, -328.00, -296.04, H_FOUNDATION_Y, H_BASE_Y, Color(0.98, 1.02, 0.94), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z6_SpineWest_Ground", -12.00, -4.24, -381.96, -328.04, H_FOUNDATION_Y, H_BASE_Y, Color(0.98, 1.02, 0.94), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z6_SpineEast_Ground",  4.24,  12.00, -381.96, -328.04, H_FOUNDATION_Y, H_BASE_Y, Color(0.98, 1.02, 0.94), LAYER_WALKABLE)

	# Zone 7 South Approach & East Emerald Lake / Waterfall Terraces (`x = +12.04..+88.00`)
	_add_r37_grass_cliff_box(g, "R37_Z7_SouthApproach_Ground", 24.04, 88.00, -328.00, -290.04, H_FOUNDATION_Y, H_BASE_Y, Color(0.97, 1.02, 0.93), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z7_WestShoreFlat_Ground", 12.04, 21.96, -381.96, -328.04, H_FOUNDATION_Y, H_BASE_Y, Color(0.97, 1.02, 0.93), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z7_WestShoreRim_Ground",  22.00, 27.96, -340.00, -328.04, H_FOUNDATION_Y, H_BASE_Y, Color(0.97, 1.02, 0.93), LAYER_WALKABLE)
	_add_sloped_z_slab(
		g, "R37_Z7_LakeApproach_Ramp",
		32.00, 44.00, -328.04, -334.00, H_BASE_Y, H_PAVILION_Y, H_FOUNDATION_Y, H_FOUNDATION_Y,
		"r36_outskirts_dirt_edge", 3.6, Color(0.96, 0.94, 0.88), LAYER_WALKABLE
	)
	_add_r37_grass_cliff_box(g, "R37_Z7_SouthLakeRim_Ground", 28.00, 78.00, -339.96, -334.04, H_FOUNDATION_Y, H_PAVILION_Y, Color(0.96, 1.00, 0.92), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z7_SouthEastBank_Ground", 44.04, 78.00, -334.00, -328.04, H_FOUNDATION_Y, H_BASE_Y, Color(0.97, 1.02, 0.93), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z7_SouthWestCorner_Ground", 28.00, 31.96, -334.00, -328.04, H_FOUNDATION_Y, H_BASE_Y, Color(0.97, 1.02, 0.93), LAYER_WALKABLE)

	# Emerald Lakebed (`x = +28..+78, z = -394..-340, y = 9.80m`) + North Waterfall Shelf + East Cliff Wall
	_add_r37_box_uv(g, "R37_Z7_LakeBed_Ground", 28.00, 78.00, -394.00, -340.00, H_FOUNDATION_Y, H_POOL_BED_Y, "water_stone_moss", 3.8, Color(0.56, 0.68, 0.64), LAYER_WALKABLE)
	_add_r37_grass_cliff_sloped_x(
		g, "R37_Z7_WestShoreRamp_S",
		22.00, 27.96, -361.46, -340.04, H_BASE_Y, H_PAVILION_Y, H_FOUNDATION_Y, H_FOUNDATION_Y,
		"r36_outskirts_meadow_grass", 4.4, Color(0.96, 1.00, 0.92), LAYER_WALKABLE
	)
	_add_r37_grass_cliff_sloped_x(
		g, "R37_Z7_WestShoreRamp_N",
		22.00, 27.96, -381.96, -366.54, H_BASE_Y, H_PAVILION_Y, H_FOUNDATION_Y, H_FOUNDATION_Y,
		"r36_outskirts_meadow_grass", 4.4, Color(0.96, 1.00, 0.92), LAYER_WALKABLE
	)
	_add_r37_grass_cliff_box(g, "R37_Z7_NorthShore_Ground", 16.04, 78.00, -405.96, -394.04, H_FOUNDATION_Y, H_BASE_Y, Color(0.97, 1.02, 0.93), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z7_WestNorthPocket_Ground", 12.04, 27.96, -394.00, -382.00, H_FOUNDATION_Y, H_BASE_Y, Color(0.97, 1.02, 0.93), LAYER_WALKABLE)
	_add_r37_box_uv(g, "R37_Z7_WaterfallCliff_East", 78.04, 88.00, -405.96, -328.04, H_FOUNDATION_Y, 24.40, "r36_outskirts_cliff_rock", 4.8, Color(0.86, 0.88, 0.85), LAYER_SOLID)
	_add_r37_box_uv(g, "R37_Z7_WaterfallHead_Shelf", 71.20, 78.00, -379.50, -372.50, 22.80, 24.20, "r36_outskirts_cliff_rock", 4.4, Color(0.84, 0.88, 0.86), LAYER_SOLID)

	# Zone 8 Amber & Sky-Blue Windbell Flower Sea Terraces (`x = -88.00..-12.04`) — 0 stretched green cliff drops!
	_add_r37_grass_cliff_box(g, "R37_Z8_SouthApproach_Ground", -88.00, -24.04, -328.00, -290.04, H_FOUNDATION_Y, H_BASE_Y, Color(0.98, 1.02, 0.94), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z8_Terrace1_South_Ground", -29.96, -12.04, -340.00, -328.04, H_FOUNDATION_Y, H_T1_Y, Color(0.99, 1.03, 0.92), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z8_Terrace1_Mid_Ground",   -19.96, -12.04, -348.00, -340.04, H_FOUNDATION_Y, H_T1_Y, Color(0.99, 1.03, 0.92), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z8_Terrace1_North_Ground", -29.96, -16.04, -405.96, -348.04, H_FOUNDATION_Y, H_T1_Y, Color(0.99, 1.03, 0.92), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z8_Terrace1_EastWing_Ground", -16.00, -12.04, -394.00, -348.04, H_FOUNDATION_Y, H_T1_Y, Color(0.99, 1.03, 0.92), LAYER_WALKABLE)

	# Terrace 2 (`17.50m`) + Ramp 1->2 (`x = -30..-20, z = -348..-340`)
	_add_r37_grass_cliff_sloped_x(
		g, "R37_Z8_Ramp12_Ramp",
		-29.96, -20.00, -348.00, -340.04, H_T2_Y, H_T1_Y, H_FOUNDATION_Y, H_FOUNDATION_Y,
		"r36_outskirts_dirt_edge", 3.6, Color(0.98, 0.95, 0.86), LAYER_WALKABLE
	)
	_add_r37_grass_cliff_box(g, "R37_Z8_Terrace2_South_Ground", -59.96, -30.00, -359.96, -328.04, H_FOUNDATION_Y, H_T2_Y, Color(1.01, 1.04, 0.91), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z8_Terrace2_MidA_Ground",  -47.96, -30.00, -361.96, -360.00, H_FOUNDATION_Y, H_T2_Y, Color(1.01, 1.04, 0.91), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z8_Terrace2_MidB_Ground",  -37.96, -30.00, -370.00, -362.00, H_FOUNDATION_Y, H_T2_Y, Color(1.01, 1.04, 0.91), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z8_Terrace2_North_Ground", -47.96, -30.00, -405.96, -370.04, H_FOUNDATION_Y, H_T2_Y, Color(1.01, 1.04, 0.91), LAYER_WALKABLE)

	# Terrace 3 (`21.00m`, holds Windmill at (-56, 21, -382)) + Ramp 2->3 (`x = -48..-38, z = -370..-362`)
	_add_r37_grass_cliff_sloped_x(
		g, "R37_Z8_Ramp23_Ramp",
		-47.96, -38.00, -370.00, -362.00, H_T3_Y, H_T2_Y, H_FOUNDATION_Y, H_FOUNDATION_Y,
		"r36_outskirts_dirt_edge", 3.6, Color(0.98, 0.95, 0.86), LAYER_WALKABLE
	)
	_add_r37_grass_cliff_box(g, "R37_Z8_Terrace3_West_Ground",  -88.00, -60.00, -359.96, -328.04, H_FOUNDATION_Y, H_T3_Y, Color(1.03, 1.05, 0.90), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z8_Terrace3_Mill_Ground",  -88.00, -48.00, -405.96, -360.00, H_FOUNDATION_Y, H_T3_Y, Color(1.03, 1.05, 0.90), LAYER_WALKABLE)

	# Zone 9 Grand Stair Ascent (`z = -382..-406`) + Mid Landing (`Y = 22.0m`) + Monumental Cloudcliff Altar (`Y = 26.0m`)
	_add_r37_box_uv(g, "R37_Z9_StairMid_Plaza", -16.00, 16.00, -398.96, -394.04, H_FOUNDATION_Y, H_Z9_MID_Y, "r36_ruins_flagstone_weathered", 4.0, Color(0.99, 0.97, 0.92), LAYER_WALKABLE)
	_add_r37_box_uv(g, "R37_Z9_SideCliff_W", -88.00, -38.04, -456.00, -406.04, H_FOUNDATION_Y, H_Z9_ALTAR_Y, "r36_outskirts_cliff_rock", 4.8, Color(0.88, 0.89, 0.86), LAYER_SOLID)
	_add_r37_box_uv(g, "R37_Z9_SideCliff_E",  38.04,  88.00, -456.00, -406.04, H_FOUNDATION_Y, H_Z9_ALTAR_Y, "r36_outskirts_cliff_rock", 4.8, Color(0.88, 0.89, 0.86), LAYER_SOLID)
	_add_r37_grass_cliff_box(g, "R37_Z9_LowerFlank_W", -12.00, -8.68, -394.00, -382.00, H_FOUNDATION_Y, H_BASE_Y, Color(0.97, 1.01, 0.93), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z9_LowerFlank_E",   8.68, 12.00, -394.00, -382.00, H_FOUNDATION_Y, H_BASE_Y, Color(0.97, 1.01, 0.93), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z9_StairFlank_Ground_W", -16.00, -8.68, -405.96, -399.04, H_FOUNDATION_Y, H_BASE_Y, Color(0.96, 1.00, 0.92), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z9_StairFlank_Ground_E",   8.68, 16.00, -405.96, -399.04, H_FOUNDATION_Y, H_BASE_Y, Color(0.96, 1.00, 0.92), LAYER_WALKABLE)
	_add_r37_box_uv(g, "R37_Z9_AltarCourtyard_Plaza", -24.00, 24.00, -452.00, -406.04, H_FOUNDATION_Y, H_Z9_ALTAR_Y, "r36_ruins_flagstone_weathered", 4.0, Color(1.01, 0.99, 0.94), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z9_AltarWingW_Ground", -38.00, -24.04, -456.00, -406.04, H_FOUNDATION_Y, H_Z9_ALTAR_Y, Color(0.97, 1.01, 0.92), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z9_AltarWingE_Ground",  24.04,  38.00, -456.00, -406.04, H_FOUNDATION_Y, H_Z9_ALTAR_Y, Color(0.97, 1.01, 0.92), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z9_AltarNorth_Ground", -24.00,  24.00, -456.00, -452.04, H_FOUNDATION_Y, H_Z9_ALTAR_Y, Color(0.97, 1.01, 0.92), LAYER_WALKABLE)

	# Open +26m North Cliff Drop (`H_Z9_ALTAR_Y - 0.04 = 25.96m` so sky & distant Alpine Peaks shine past Altar!) + Craggy Side Buttresses
	_add_r37_box_uv(g, "R37_PerimeterCliff_North", -92.00, 92.00, -462.00, -456.04, H_FOUNDATION_Y, H_Z9_ALTAR_Y - 0.04, "r36_outskirts_cliff_rock", 5.0, Color(0.84, 0.86, 0.84), LAYER_SOLID)
	_add_r37_box_uv(g, "R37_PerimeterButtress_NW", -92.00, -40.50, -462.00, -456.04, H_Z9_ALTAR_Y, H_CLIFF_TOP_Y + 1.5, "r36_outskirts_cliff_rock", 4.8, Color(0.84, 0.86, 0.84), LAYER_SOLID)
	_add_r37_box_uv(g, "R37_PerimeterButtress_NE",  40.50,  92.00, -462.00, -456.04, H_Z9_ALTAR_Y, H_CLIFF_TOP_Y + 1.5, "r36_outskirts_cliff_rock", 4.8, Color(0.84, 0.86, 0.84), LAYER_SOLID)
	_add_r37_box_uv(g, "R37_PerimeterCliff_West",  -92.00, -88.04, -456.00, -290.04, H_FOUNDATION_Y, H_CLIFF_TOP_Y, "r36_outskirts_cliff_rock", 5.0, Color(0.84, 0.86, 0.84), LAYER_SOLID)
	_add_r37_box_uv(g, "R37_PerimeterCliff_East",   88.04,  92.00, -456.00, -290.04, H_FOUNDATION_Y, H_CLIFF_TOP_Y, "r36_outskirts_cliff_rock", 5.0, Color(0.84, 0.86, 0.84), LAYER_SOLID)

	# Clean recessed seam fillers strictly across open walkable strips (0 ZF!)
	var open_seams: Array[Array] = [
		["R37_SeamFill_Z6W", -23.50, -4.22, -328.08, -327.96, H_BASE_Y, "r36_outskirts_meadow_grass"],
		["R37_SeamFill_Z6E",   4.22, 23.50, -328.08, -327.96, H_BASE_Y, "r36_outskirts_meadow_grass"],
		["R37_SeamFill_Z9N", -23.00, 23.00, -452.08, -451.96, H_Z9_ALTAR_Y, "r36_outskirts_meadow_grass"],
	]
	for sp: Array in open_seams:
		var sy: float = float(sp[5])
		var smi: MeshInstance3D = _add_r37_box_uv(
			g, str(sp[0]), float(sp[1]), float(sp[2]), float(sp[3]), float(sp[4]),
			sy - 0.14, sy - 0.025, str(sp[6]), 4.4, Color(0.98, 1.02, 0.94), 0, true
		)
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ---------------------------------------------------------------------------
# 3. Zone 6: Wind-Carved Canyon Gate & Wayfarer Campfire Outpost
# ---------------------------------------------------------------------------


func _build_r37_zone6_canyon_gate_and_outpost() -> void:
	var g: Node3D = _make_group("R37_Zone6_CanyonGateOutpost")

	# Sculpted canyon boulders atop the stepped cliffs framing the pass (`x = +-10.2`, clear of gateway curbs)
	for sgn: float in [-1.0, 1.0]:
		var tag: String = "W" if sgn < 0.0 else "E"
		_add_outskirts_boulder(g, "R37_CanyonGateBoulder_%s0" % tag, Vector3(sgn * 10.2, 17.60 - 0.14, -292.6), Vector3(1.5, 1.8, 1.5), sgn * 24.0, sgn < 0.0, 17.8, 17.60)
		_add_outskirts_boulder(g, "R37_CanyonRimBoulder_%s1" % tag, Vector3(sgn * 16.5, 17.60 - 0.12, -293.0), Vector3(1.8, 1.9, 1.6), sgn * -36.0, sgn > 0.0, 17.8, 17.60)

		# Stepped rocky canyon shoulders framing Zone 6 north of the stone archway (`>=3m` clear of chests & camp, 0 coplanar faces!)
		var sx0: float = -23.80 if sgn < 0.0 else 20.20
		var sx1: float = -20.20 if sgn < 0.0 else 23.80
		var sx0_2: float = -23.80 if sgn < 0.0 else 20.80
		var sx1_2: float = -20.80 if sgn < 0.0 else 23.80
		_add_r37_box_uv(g, "R37_CanyonPassShoulder_%s1" % tag, sx0, sx1, -310.00, -296.24, H_BASE_Y + 0.02, 17.10, "r36_outskirts_cliff_rock", 4.2, Color(0.86, 0.87, 0.83), LAYER_SOLID, true)
		_add_r37_box_uv(g, "R37_CanyonPassShoulder_%s2" % tag, sx0_2, sx1_2, -324.00, -310.12, H_BASE_Y + 0.02, 15.85, "r36_outskirts_cliff_rock", 4.2, Color(0.88, 0.88, 0.84), LAYER_SOLID, true)
		_add_outskirts_boulder(g, "R37_CanyonPassCrag_%s0" % tag, Vector3(sgn * 14.8, H_BASE_Y - 0.16, -302.5), Vector3(1.20, 1.30, 1.20), sgn * 32.0, sgn > 0.0, H_BASE_Y + 0.3, H_BASE_Y)
		_add_outskirts_boulder(g, "R37_CanyonPassCrag_%s1" % tag, Vector3(sgn * 19.2, H_BASE_Y - 0.16, -299.6), Vector3(1.45, 1.60, 1.40), sgn * -22.0, sgn < 0.0, H_BASE_Y + 0.3, H_BASE_Y)
		_add_outskirts_boulder(g, "R37_CanyonPassCrag_%s2" % tag, Vector3(sgn * 22.4, 15.85 - 0.16, -314.0), Vector3(1.50, 1.55, 1.45), sgn * 48.0, sgn > 0.0, 16.0, 15.85)

	# Carved Twin-Pillar Stone Gateway Archway at (0.0, 14.0, -297.0)
	var arch_z: float = -297.0
	for sgn_a: float in [-1.0, 1.0]:
		var atag: String = "W" if sgn_a < 0.0 else "E"
		var ax: float = sgn_a * 5.60
		_mats.add_solid_prop_box(g, "CanyonGatePlinth_%s" % atag, Vector3(ax, H_BASE_Y + 0.28, arch_z), Vector3(2.20, 0.56, 2.20), Vector3.ZERO, "r36_ruins_carved_stone", 2.4, Color(0.92, 0.90, 0.85), LAYER_SOLID, true)
		_mats.add_solid_prop_box(g, "CanyonGatePillar_%s" % atag, Vector3(ax, H_BASE_Y + 3.25, arch_z), Vector3(1.70, 5.40, 1.70), Vector3.ZERO, "r36_ruins_carved_stone", 3.0, Color(0.89, 0.88, 0.84), LAYER_SOLID, true)
		_mats.add_solid_prop_box(g, "CanyonGateCap_%s" % atag, Vector3(ax, H_BASE_Y + 6.15, arch_z), Vector3(2.14, 0.42, 2.14), Vector3.ZERO, "r36_ruins_carved_stone", 2.4, Color(0.96, 0.93, 0.88), LAYER_SOLID, true)
		var lpos: Vector3 = Vector3(ax - sgn_a * 1.10, H_BASE_Y + 4.35, arch_z)
		var c_l: int = g.get_child_count()
		_Props3D.add_3d_lantern(g, _mats, "CanyonGateLantern_%s" % atag, lpos, 0.46, 0.56, 1.60, true)
		for ci: int in range(c_l, g.get_child_count()):
			_rename_child_meshes_prefix(g.get_child(ci), "Lantern_")
		var gl: OmniLight3D = OmniLight3D.new()
		gl.name = "CanyonGateLight_%s" % atag
		gl.position = lpos + Vector3(0.0, 0.35, 0.0)
		gl.light_color = Color("#FFD288")
		gl.light_energy = 1.65
		gl.omni_range = 13.0
		gl.shadow_enabled = false
		g.add_child(gl)
		_register_light(gl, true, 0.08, 0.8 if sgn_a < 0.0 else 1.9)
		var b_arm: Node3D = Node3D.new()
		b_arm.name = "R37_GateBannerArm_%s" % atag
		b_arm.position = Vector3(ax, H_BASE_Y, arch_z)
		g.add_child(b_arm)
		_mats.add_solid_prop_box(b_arm, "ArmBar", Vector3(0.0, 4.90, 0.98), Vector3(0.14, 0.12, 0.34), Vector3.ZERO, "timber_beam_dark", 1.4, Color.WHITE, LAYER_SOLID, true)
		var c_b: int = b_arm.get_child_count()
		_Kit30.add_pennant_banner(b_arm, _mats, "GateBanner_%s" % atag, Vector3(0.0, 3.00, 1.14), 0.76, 1.82, 0.0, "teal_festival", true)
		for ci: int in range(c_b, b_arm.get_child_count()):
			_rename_child_meshes_prefix(b_arm.get_child(ci), "Banner_")
		_record_audit("r37_canyon_gate_pillar_%s" % atag.to_lower(), "landmark", Vector3(ax, H_BASE_Y, arch_z), Vector3(2.2, 6.4, 2.2), H_BASE_Y, g)

	_mats.add_solid_prop_box(g, "CanyonGateLintel", Vector3(0.0, H_BASE_Y + 6.80, arch_z), Vector3(13.60, 0.92, 1.92), Vector3.ZERO, "r36_ruins_carved_stone", 3.2, Color(0.92, 0.90, 0.86), LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "CanyonGateKeystone", Vector3(0.0, H_BASE_Y + 7.50, arch_z), Vector3(1.55, 0.56, 2.12), Vector3.ZERO, "r36_ruins_carved_stone", 1.8, Color(0.98, 0.96, 0.90), LAYER_SOLID, true)

	# Roadside highway lanterns along Zone 6 spine
	for lz: float in [-312.0, -338.0, -366.0]:
		_add_outskirts_lantern_post(g, "R37_HighwayLamp_W_%.0f" % absf(lz), Vector3(-4.55, H_BASE_Y, lz), 90.0, true, 1.45, 9.5, absf(lz) * 0.1)
		_add_outskirts_lantern_post(g, "R37_HighwayLamp_E_%.0f" % absf(lz), Vector3( 4.55, H_BASE_Y, lz), -90.0, false, 1.4, 8.0, absf(lz) * 0.13)

	# Wayfarer Campfire Outpost at (-10.5, 14.0, -314.0)
	var camp_pos: Vector3 = Vector3(-10.5, H_BASE_Y, -314.0)
	var cf: Node3D = Node3D.new()
	cf.name = "R37_WayfarerCampfire"
	cf.position = camp_pos
	g.add_child(cf)
	for si: int in range(8):
		var ang: float = float(si) * TAU / 8.0
		var sp: Vector3 = Vector3(cos(ang) * 0.82, 0.16, sin(ang) * 0.82)
		_mats.add_solid_prop_box(cf, "CampStone_%d" % si, sp, Vector3(0.40, 0.34, 0.36), Vector3(0.0, -rad_to_deg(ang), 0.0), "r36_ruins_carved_stone", 1.4, Color(0.84, 0.82, 0.78), LAYER_SOLID, true)
	for li: int in range(3):
		var la: float = float(li) * 60.0 + 18.0
		_mats.add_solid_prop_box(cf, "CampLog_%d" % li, Vector3(0.0, 0.16 + float(li) * 0.055, 0.0), Vector3(1.02, 0.18, 0.18), Vector3(8.0, la, 0.0), "timber_beam_dark", 1.2, Color(0.55, 0.42, 0.34), LAYER_SOLID, true)
	var camp_ember_mat: ShaderMaterial = _mats.get_world_mat("r36_ruins_carved_stone", Vector2.ONE, Color(1.52, 0.56, 0.14), false, false, 2.25, Color(1.0, 0.40, 0.08))
	var camp_ember_poly: Array[Vector2] = []
	for cei: int in range(8):
		var cea: float = float(cei) / 8.0 * TAU
		camp_ember_poly.append(Vector2(cos(cea) * 0.44, sin(cea) * 0.44))
	var c_emb: MeshInstance3D = MeshInstance3D.new()
	c_emb.name = "CampfireEmberGlow"
	c_emb.mesh = _foliage._build_chamfered_patch_mesh(camp_ember_poly, -0.02, 0.09, 0.10, 0.8, camp_ember_mat)
	c_emb.position = Vector3(0.0, 0.12, 0.0)
	c_emb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c_emb.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	cf.add_child(c_emb)
	_mats.mark_no_batch(c_emb)

	var c_fl_mat: ShaderMaterial = _make_r36_brazier_nova_flame_mat()
	var c_fl: MeshInstance3D = MeshInstance3D.new()
	c_fl.name = "CampfireFlame"
	c_fl.mesh = _build_crossed_tapered_flame_quads_mesh(c_fl_mat)
	c_fl.position = Vector3(0.0, 0.18, 0.0)
	c_fl.scale = Vector3(0.85, 0.82, 0.85)
	c_fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c_fl.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	cf.add_child(c_fl)
	_mats.mark_no_batch(c_fl)
	_flame_plumes.append({"node": c_fl, "base_pos": c_fl.position, "phase": 0.42})

	var c_ol: OmniLight3D = OmniLight3D.new()
	c_ol.name = "CampfireWarmLight"
	c_ol.position = Vector3(0.0, 1.15, 0.0)
	c_ol.light_color = Color("#FFA44C")
	c_ol.light_energy = 2.35
	c_ol.omni_range = 13.0
	c_ol.omni_attenuation = 1.20
	c_ol.shadow_enabled = false
	cf.add_child(c_ol)
	_register_light(c_ol, true, 0.16, 0.5)
	_record_audit("r37_wayfarer_campfire", "prop", camp_pos, Vector3(1.7, 0.55, 1.7), H_BASE_Y, cf)

	_build_canvas_tent(g, "R37_RangerTent", Vector3(-15.5, H_BASE_Y, -317.8), 32.0, "awning_teal_gold")
	_build_log_bench(g, "R37_CampBench_E", Vector3(-8.2, H_BASE_Y, -315.4), -68.0)
	_build_log_bench(g, "R37_CampBench_N", Vector3(-10.8, H_BASE_Y, -316.8), 10.0)
	_add_barrel(g, "R37_CampBarrel_0", Vector3(-12.6, H_BASE_Y, -315.5), 1.0, 22.0)
	_mats.add_solid_prop_box(g, "R37_CampSupplyCrate", Vector3(-13.4, H_BASE_Y + 0.34, -314.2), Vector3(0.76, 0.68, 0.76), Vector3(0.0, 14.0, 0.0), "market_fruit_crates", 1.2, Color.WHITE, LAYER_SOLID, true)
	_record_audit("r37_camp_supply_crate", "prop", Vector3(-13.4, H_BASE_Y, -314.2), Vector3(0.76, 0.68, 0.76), H_BASE_Y, g)


# ---------------------------------------------------------------------------
# 4. Zone 7: Emerald Alpine Pool, Waterfall (`+24m->11.4m`), Footbridge & Pavilion
# ---------------------------------------------------------------------------


func _build_r37_zone7_emerald_waterfall_and_pavilion() -> void:
	var g: Node3D = _make_group("R37_Zone7_EmeraldLakePavilion")

	# 1. Emerald Alpine Pool Sheet (`x: +28..+78, z: -394..-340, Y = 11.40m`)
	var wmat: ShaderMaterial = _mats.get_emerald_water_mat(false, Vector2(-0.8, 0.25), 22.0, 0.09, 0.94)
	_water_mats.append(wmat)
	var wst: SurfaceTool = SurfaceTool.new()
	wst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p00: Vector3 = Vector3(28.0, H_WATER_Y, -394.0)
	var p10: Vector3 = Vector3(78.0, H_WATER_Y, -394.0)
	var p11: Vector3 = Vector3(78.0, H_WATER_Y, -340.0)
	var p01: Vector3 = Vector3(28.0, H_WATER_Y, -340.0)
	_mats._emit_quad_uv(wst, p00, p10, p11, p01, Vector3.UP, Vector2(0.0, 0.0), Vector2(5.0, 0.0), Vector2(5.0, 5.4), Vector2(0.0, 5.4))
	wst.generate_tangents()
	var wmi: MeshInstance3D = MeshInstance3D.new()
	wmi.name = "R37_EmeraldLakeWater"
	wmi.mesh = wst.commit()
	wmi.material_override = wmat
	wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	g.add_child(wmi)
	_mats.mark_no_batch(wmi)

	# 2. Dramatic Highland Waterfall (`+24.0m -> +11.4m` at `x = 72.0, z = -376.0`) seated on lakebed `H_POOL_BED_Y` (`gap=0`)
	_add_outskirts_boulder(g, "R37_WaterfallCliffRock_N", Vector3(75.5, H_POOL_BED_Y - 0.15, -381.2), Vector3(2.1, 4.2, 2.0), 22.0, true, H_WATER_Y + 1.0, H_POOL_BED_Y)
	_add_outskirts_boulder(g, "R37_WaterfallCliffRock_S", Vector3(75.5, H_POOL_BED_Y - 0.15, -370.8), Vector3(2.1, 4.1, 2.0), -28.0, false, H_WATER_Y + 1.0, H_POOL_BED_Y)
	_add_outskirts_boulder(g, "R37_WaterfallPlungeRock", Vector3(69.8, H_POOL_BED_Y - 0.18, -376.0), Vector3(1.5, 2.4, 1.6), 48.0, false, H_WATER_Y + 0.5, H_POOL_BED_Y)
	# Waterfall lip gorge rocks + staggered rear-corner cliff buttress boulders (`02` polish)
	_add_outskirts_boulder(g, "R37_WaterfallLipRock_N", Vector3(78.9, 24.40 - 0.16, -380.8), Vector3(1.25, 1.40, 1.35), -24.0, true, 24.6, 24.40)
	_add_outskirts_boulder(g, "R37_WaterfallLipRock_S", Vector3(78.9, 24.40 - 0.16, -371.2), Vector3(1.25, 1.38, 1.35),  28.0, false, 24.6, 24.40)
	_add_outskirts_boulder(g, "R37_WaterfallCrestRock_Back", Vector3(83.2, 24.40 - 0.18, -376.0), Vector3(1.65, 2.05, 1.80),  12.0, true, 24.6, 24.40)
	_add_outskirts_boulder(g, "R37_LakeCornerButtress_0", Vector3(75.8, H_BASE_Y - 0.16, -403.4), Vector3(1.55, 2.30, 1.55), -36.0, true, H_BASE_Y + 0.5, H_BASE_Y)
	_add_outskirts_boulder(g, "R37_LakeCornerButtress_1", Vector3(75.6, H_BASE_Y - 0.16, -396.6), Vector3(1.25, 1.55, 1.25),  44.0, false, H_BASE_Y + 0.4, H_BASE_Y)
	var wf_mat: ShaderMaterial = _mats.get_waterfall_mat(1.78)
	_water_mats.append(wf_mat)
	_mats.add_r27_glb_instance(
		g, "R37_HighlandWaterfallSheet_Main", "curved_waterfall_sheet.glb",
		Vector3(72.6, 23.6, -376.0), Vector3(1.55, 1.48, 1.15), -90.0, {"_all": wf_mat}, false, false
	)
	_mats.add_r27_glb_instance(
		g, "R37_HighlandWaterfallSheet_Foam", "curved_waterfall_sheet.glb",
		Vector3(71.8, 22.8, -376.0), Vector3(1.20, 1.38, 0.95), -90.0, {"_all": wf_mat}, false, false
	)

	# 3. West Stone Stepping Causeway (`x = 22..30, Y = 14.0 -> 12.6m`) + Timber Arch Footbridge (`x = 30.04..42.40`)
	_add_sloped_x_slab(
		g, "R37_LakeCauseway_Ramp",
		22.00, 29.96, -366.50, -361.50, H_BASE_Y, H_PAVILION_Y, H_POOL_BED_Y - 0.5, H_POOL_BED_Y - 0.5,
		"r36_ruins_flagstone_weathered", 3.6, Color(0.96, 0.94, 0.89), LAYER_WALKABLE
	)
	for cz_s: float in [-366.40, -361.60]:
		_add_guard_line_22(
			g, "R37_LakeCauseway_Guard22_%.0f" % absf(cz_s),
			Vector3(22.00, H_BASE_Y, cz_s), Vector3(29.96, H_PAVILION_Y, cz_s)
		)
	# Mossy stone pool-bed escape steps beside Pavilion & West Shore (prevents [42.4, 9.8, -365.5] pit lock)
	_add_sloped_x_slab(
		g, "R37_Z7_PoolEscapeRamp_N",
		35.20, 42.85, -370.80, -366.35, H_POOL_BED_Y, H_PAVILION_Y, H_POOL_BED_Y - 0.5, H_POOL_BED_Y - 0.5,
		"water_stone_moss", 2.8, Color(0.86, 0.92, 0.88), LAYER_WALKABLE
	)
	_add_sloped_x_slab(
		g, "R37_Z7_PoolEscapeRamp_S",
		35.20, 42.85, -361.65, -357.20, H_POOL_BED_Y, H_PAVILION_Y, H_POOL_BED_Y - 0.5, H_POOL_BED_Y - 0.5,
		"water_stone_moss", 2.8, Color(0.86, 0.92, 0.88), LAYER_WALKABLE
	)
	_add_sloped_x_slab(
		g, "R37_Z7_PoolEscapeShore_S",
		27.96, 35.00, -346.00, -340.00, H_BASE_Y, H_POOL_BED_Y, H_POOL_BED_Y - 0.5, H_POOL_BED_Y - 0.5,
		"water_stone_moss", 2.8, Color(0.86, 0.92, 0.88), LAYER_WALKABLE
	)
	var fx0: float = 30.04
	var fx1: float = 42.36
	var f_segs: int = 6
	var f_zc: float = -364.0
	for si: int in range(f_segs):
		var sx0: float = lerpf(fx0, fx1, float(si) / float(f_segs))
		var sx1: float = lerpf(fx0, fx1, float(si + 1) / float(f_segs)) - 0.004
		var t0: float = (sx0 - fx0) / (fx1 - fx0)
		var t1: float = (sx1 - fx0) / (fx1 - fx0)
		var y0: float = H_PAVILION_Y + 0.72 * sin(t0 * PI)
		var y1: float = H_PAVILION_Y + 0.72 * sin(t1 * PI)
		_add_sloped_x_slab(
			g, "R37_LakeFootbridge_Deck_%d" % si,
			sx0, sx1, f_zc - 2.10, f_zc + 2.10, y0, y1, y0 - 0.28, y1 - 0.28,
			"wood_deck_bridge", 2.4, Color(0.98, 0.90, 0.78), LAYER_WALKABLE
		)
		for sz_s: float in [-1.0, 1.0]:
			var z_r0: float = f_zc + sz_s * 1.94 - 0.11
			var z_r1: float = f_zc + sz_s * 1.94 + 0.11
			_add_sloped_x_slab(
				g, "R37_LakeFootbridge_Rail_%d_%d" % [si, int(sz_s)],
				sx0, sx1, z_r0, z_r1, y0 + 0.96, y1 + 0.96, y0 + 0.80, y1 + 0.80,
				"wood_oak_furniture", 2.0, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL
			)
			_add_guard_line_22(
				g, "R37_LakeFootbridge_Guard22_%d_%d" % [si, int(sz_s)],
				Vector3(sx0, y0, f_zc + sz_s * 1.98), Vector3(sx1, y1, f_zc + sz_s * 1.98)
			)
	for x_bent: float in [30.2, 34.2, 38.2, 42.1]:
		var yb: float = H_PAVILION_Y + 0.72 * sin(((x_bent - fx0) / (fx1 - fx0)) * PI)
		for sz_b: float in [-1.94, 1.94]:
			_mats.add_solid_prop_box(
				g, "R37_LakeFootbridge_Post_%.0f_%.0f" % [x_bent, sz_b],
				Vector3(x_bent, (H_POOL_BED_Y + yb + 1.08) * 0.5, f_zc + sz_b),
				Vector3(0.28, (yb + 1.08) - H_POOL_BED_Y, 0.28),
				Vector3.ZERO, "timber_beam_dark", 1.8, Color.WHITE, LAYER_SOLID, true
			)

	# North Stepping-Stone Causeway linking Pavilion (+48, 12.6, -364) to Waterfall North Shore (+48, 14.0, -394)
	for st_i: int in range(6):
		var t_s: float = (float(st_i) + 0.5) / 6.0
		var sz_c: float = lerpf(-370.2, -392.8, t_s)
		var sy_top: float = lerpf(H_PAVILION_Y, H_BASE_Y, t_s)
		_add_r37_box_uv(
			g, "R37_LakeSteppingGround_%d" % st_i,
			45.80, 50.20, sz_c - 1.65, sz_c + 1.65, H_POOL_BED_Y - 0.30, sy_top,
			"r36_ruins_flagstone_weathered", 2.6, Color(0.95, 0.94, 0.90), LAYER_WALKABLE
		)

	# 4. Octagonal Lakeside Stone Pavilion at (+48.0, 12.6, -364.0)
	var pav_pos: Vector3 = Vector3(48.0, H_PAVILION_Y, -364.0)
	var pav: Node3D = Node3D.new()
	pav.name = "R37_LakesideStonePavilion"
	pav.position = pav_pos
	g.add_child(pav)

	var dais_poly: Array[Vector2] = []
	for oi: int in range(8):
		var oa: float = float(oi) / 8.0 * TAU + deg_to_rad(22.5)
		dais_poly.append(Vector2(cos(oa) * 5.45, sin(oa) * 5.45))
	var dais_mat: ShaderMaterial = _mats.get_world_mat("r36_ruins_flagstone_weathered", Vector2.ONE, Color(0.99, 0.97, 0.93), false, false)
	var dais_mi: MeshInstance3D = MeshInstance3D.new()
	dais_mi.name = "PavilionOctagonDais"
	dais_mi.mesh = _foliage._build_chamfered_patch_mesh(dais_poly, H_POOL_BED_Y - H_PAVILION_Y - 0.40, 0.025, 0.25, 3.6, dais_mat)
	dais_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	dais_mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	pav.add_child(dais_mi)
	_mats._register_mesh_for_batch(dais_mi, true)
	_mats.add_world_collider_box(pav, "PavilionDais_Col", Vector3(0.0, -1.40, 0.0), Vector3(10.60, 2.85, 10.60), 0.0, LAYER_WALKABLE, true)

	for pi: int in range(8):
		var pa: float = float(pi) / 8.0 * TAU + deg_to_rad(22.5)
		var px: float = cos(pa) * 4.25
		var pz: float = sin(pa) * 4.25
		_mats.add_solid_prop_box(pav, "PavilionColBase_%d" % pi, Vector3(px, 0.24, pz), Vector3(0.76, 0.44, 0.76), Vector3.ZERO, "r36_ruins_carved_stone", 1.8, Color(0.94, 0.92, 0.88), LAYER_SOLID, true)
		_mats.add_solid_cylinder(pav, "PavilionCol_%d" % pi, Vector3(px, 0.46, pz), 0.28, 3.60, "r36_ruins_carved_stone", 8, 2.2, Color(0.92, 0.90, 0.86), LAYER_SOLID, true)
	_mats.add_solid_prop_box(pav, "PavilionRoofDeck", Vector3(0.0, 4.18, 0.0), Vector3(9.40, 0.34, 9.40), Vector3.ZERO, "timber_beam_dark", 2.4, Color.WHITE, LAYER_SOLID, true)
	_Props3D.add_3d_conical_turret(pav, _mats, "PavilionRoofCone", Vector3(0.0, 4.35, 0.0), Vector3(4.25, 2.40, 4.25), 22.5, "roof_slate_blue", Color(0.88, 0.95, 1.00))
	var c_pl: int = pav.get_child_count()
	_Props3D.add_3d_lantern(pav, _mats, "PavilionCenterLantern", Vector3(0.0, 3.35, 0.0), 0.50, 0.62, 1.65, true)
	for ci: int in range(c_pl, pav.get_child_count()):
		_rename_child_meshes_prefix(pav.get_child(ci), "Lantern_")
	var pav_ol: OmniLight3D = OmniLight3D.new()
	pav_ol.name = "PavilionWarmLight"
	pav_ol.position = Vector3(0.0, 3.20, 0.0)
	pav_ol.light_color = Color("#FFD288")
	pav_ol.light_energy = 2.05
	pav_ol.omni_range = 14.0
	pav_ol.shadow_enabled = false
	pav.add_child(pav_ol)
	_register_light(pav_ol, true, 0.08, 1.4)
	_mats.add_solid_cylinder(pav, "PavilionTeaPedestal", Vector3(0.0, -0.01, 0.0), 0.58, 0.88, "r36_ruins_carved_stone", 8, 1.6, Color(0.95, 0.93, 0.88), LAYER_SOLID, true)
	_record_audit("r37_lakeside_pavilion", "landmark", pav_pos, Vector3(10.5, 6.8, 10.5), H_PAVILION_Y, pav)


# ---------------------------------------------------------------------------
# 5. Zone 8: Amber & Sky-Blue Flower Terraces, Jumpable Ledges & Windmill
# ---------------------------------------------------------------------------


func _build_r37_zone8_flower_terraces_and_windmill() -> void:
	var g: Node3D = _make_group("R37_Zone8_FlowerTerracesWindmill")

	# Sculpted stone ramp cheek guardrails (1->2 and 2->3) + continuous retaining walls matching Terrace 2/3 rims
	for rz1: float in [-348.18, -339.82]:
		_add_sloped_x_slab(
			g, "R37_Ramp12_Guardrail_%.0f" % rz1,
			-29.96, -20.00, rz1 - 0.16, rz1 + 0.16, H_T2_Y + 0.36, H_T1_Y + 0.36, H_T2_Y - 0.38, H_T1_Y - 0.38,
			"r36_ruins_carved_stone", 2.4, Color(0.92, 0.90, 0.85), LAYER_SOLID | LAYER_GUARDRAIL
		)
		_add_guard_line_22(g, "R37_Ramp12_Guard22_%.0f" % absf(rz1), Vector3(-29.96, H_T2_Y, rz1), Vector3(-20.00, H_T1_Y, rz1))
	for rz2: float in [-370.18, -361.82]:
		_add_sloped_x_slab(
			g, "R37_Ramp23_Guardrail_%.0f" % rz2,
			-47.96, -38.00, rz2 - 0.16, rz2 + 0.16, H_T3_Y + 0.36, H_T2_Y + 0.36, H_T3_Y - 0.38, H_T2_Y - 0.38,
			"r36_ruins_carved_stone", 2.4, Color(0.92, 0.90, 0.85), LAYER_SOLID | LAYER_GUARDRAIL
		)
		_add_guard_line_22(g, "R37_Ramp23_Guard22_%.0f" % absf(rz2), Vector3(-47.96, H_T3_Y, rz2), Vector3(-38.00, H_T2_Y, rz2))
	_add_retaining_parapet_x(g, "R37_T2Wall_EastS", -30.00, -339.40, -328.40, H_T1_Y, H_T2_Y)
	_add_retaining_parapet_x(g, "R37_T2Wall_EastN", -30.00, -403.50, -348.60, H_T1_Y, H_T2_Y)
	_add_retaining_parapet_x(g, "R37_T3Wall_EastN", -48.00, -405.50, -370.60, H_T2_Y, H_T3_Y)
	_add_retaining_parapet_x(g, "R37_T3Wall_WestS", -60.00, -359.40, -328.40, H_T2_Y, H_T3_Y)
	_add_retaining_parapet_z(g, "R37_T3Wall_NorthRim", -87.40, -48.40, -406.00, H_BASE_Y, H_T3_Y)
	# South step retaining wall (`x = -59.80..-48.30`, `z = -360.00`) closing Terrace 3's drop cleanly (`0` stray plank near Ramp23!)
	_mats.add_solid_prop_box(
		g, "R37_T3Wall_SouthStep_Face", Vector3(-54.05, (H_T2_Y + H_T3_Y) * 0.5, -359.86),
		Vector3(11.30, (H_T3_Y - H_T2_Y) - 0.04, 0.44), Vector3.ZERO,
		"stone_foundation", 3.4, Color(0.92, 0.90, 0.86), LAYER_SOLID, true
	)
	_mats.add_solid_prop_box(
		g, "R37_T3Wall_SouthStep_Cope", Vector3(-54.05, H_T3_Y + 0.17, -360.22),
		Vector3(11.50, 0.30, 0.54), Vector3.ZERO,
		"curb_stone", 2.8, Color(0.98, 0.95, 0.90), LAYER_SOLID | LAYER_GUARDRAIL, true
	)
	_add_split_rail_fence(g, "R37_T3Wall_SouthStep_Fence", Vector3(-59.60, H_T3_Y, -360.28), Vector3(-48.70, H_T3_Y, -360.28))

	# Natural mossy cliff rock clusters anchoring Terrace slopes & drops (`>= 3.6m` clear of all fences, paths, ramps, windmill & chests!)
	var terrace_rocks: Array[Array] = [
		["R37_Z8_RockT2_S1", Vector3(-26.0, H_T1_Y - 0.15, -333.5), Vector3(0.95, 1.00, 1.00),  22.0, true,  H_T1_Y],
		["R37_Z8_RockT2_N1", Vector3(-25.8, H_T1_Y - 0.15, -355.0), Vector3(1.00, 1.05, 1.00), -34.0, false, H_T1_Y],
		["R37_Z8_RockT2_N2", Vector3(-25.8, H_T1_Y - 0.15, -384.0), Vector3(1.00, 1.08, 1.05),  48.0, true,  H_T1_Y],
		["R37_Z8_RockT3_S1", Vector3(-56.0, H_T2_Y - 0.15, -336.5), Vector3(0.96, 1.00, 1.00), -18.0, true,  H_T2_Y],
		["R37_Z8_RockT3_S2", Vector3(-53.5, H_T2_Y - 0.15, -355.8), Vector3(0.95, 0.96, 0.95),  36.0, false, H_T2_Y],
		["R37_Z8_RockT3_N1", Vector3(-44.0, H_T2_Y - 0.15, -382.5), Vector3(0.96, 1.00, 1.00), -28.0, true,  H_T2_Y],
		["R37_Z8_RockT3_Over", Vector3(-83.2, H_T3_Y - 0.15, -366.0), Vector3(1.18, 1.25, 1.15),  16.0, true,  H_T3_Y],
		["R37_Z8_RockT3_Mill", Vector3(-70.5, H_T3_Y - 0.15, -395.5), Vector3(1.30, 1.40, 1.25), -42.0, false, H_T3_Y],
	]
	for tr: Array in terrace_rocks:
		var r_fy: float = float(tr[5])
		_add_outskirts_boulder(g, str(tr[0]), tr[1] as Vector3, tr[2] as Vector3, float(tr[3]), bool(tr[4]), r_fy + 0.3, r_fy)

	# Jumpable Rocky Overlook Ledges (`-83.5..-75.0, z=-346..-338`, +0.8m -> +1.6m) holding cliff chest
	_add_r37_box_uv(g, "R37_CliffOverlook_Floor1", -77.46, -75.00, -346.00, -338.00, H_T3_Y - 0.15, 21.80, "r36_outskirts_cliff_rock", 3.4, Color(0.88, 0.90, 0.87), LAYER_WALKABLE)
	_add_r37_box_uv(g, "R37_CliffOverlook_Floor2", -83.50, -77.50, -346.00, -338.00, H_T3_Y - 0.15, 22.60, "r36_outskirts_cliff_rock", 3.4, Color(0.90, 0.92, 0.88), LAYER_WALKABLE)

	# Ancient Highland Stone Windmill Tower at (-56.0, 21.0, -382.0)
	var wm_pos: Vector3 = Vector3(-56.0, H_T3_Y, -382.0)
	var m: Node3D = Node3D.new()
	m.name = "R37_AncientHighlandWindmill"
	m.position = wm_pos
	m.rotation_degrees.y = 148.0
	g.add_child(m)

	_mats.add_solid_prop_box(m, "MillPlinth", Vector3(0.0, 0.22, 0.0), Vector3(5.80, 0.48, 5.80), Vector3.ZERO, "r36_ruins_carved_stone", 2.8, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(m, "MillStoneBase", Vector3(0.0, 2.55, 0.0), Vector3(5.00, 4.20, 5.00), Vector3.ZERO, "r36_ruins_carved_stone", 3.2, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(m, "MillUpperLoft", Vector3(0.0, 6.45, 0.0), Vector3(4.36, 3.60, 4.36), Vector3.ZERO, "plaster_timber_cream", 3.2, Color.WHITE, LAYER_SOLID, true)
	_mats.add_sloped_roof(m, "MillRoof", Vector3(0.0, 8.26, 0.0), 5.20, 5.20, 2.25, 0.0, "roof_slate_blue", 2.6, Color(0.92, 0.96, 1.00), true, false, "plaster_timber_cream", true)
	_mats.add_solid_prop_box(m, "MillPorchDeck", Vector3(0.0, 0.11, 3.10), Vector3(2.90, 0.24, 1.38), Vector3.ZERO, "wood_planks_oak", 1.8, Color.WHITE, LAYER_WALKABLE, true)
	for px: float in [-1.25, 1.25]:
		_mats.add_solid_prop_box(m, "MillPorchPost_%.1f" % px, Vector3(px, 1.50, 3.62), Vector3(0.22, 2.55, 0.22), Vector3.ZERO, "timber_beam_dark", 1.6, Color.WHITE, LAYER_SOLID, true)
	_mats.add_sloped_roof(m, "MillPorchRoof", Vector3(0.0, 2.80, 3.16), 3.20, 1.52, 0.66, 0.0, "roof_slate_blue", 2.0, Color.WHITE, true, false, "timber_beam_dark", true)
	_Kit30.build_3d_static_door(m, _mats, "MillBarn3DDoor", Vector3(0.0, 0.24, 2.52), 1.86, 2.48, 0.0, "cottage", true)
	for wz_y: float in [2.45, 6.35]:
		var wz: float = 2.56 if wz_y < 4.0 else 2.24
		_mats.add_solid_prop_box(m, "MillWinE_%.1f" % wz_y, Vector3(wz, wz_y, 0.0), Vector3(0.16, 1.25, 1.05), Vector3.ZERO, "window_warm_leaded", 1.4, Color(1.06, 0.98, 0.86), LAYER_SOLID, true)
		_mats.add_solid_prop_box(m, "MillWinW_%.1f" % wz_y, Vector3(-wz, wz_y, 0.0), Vector3(0.16, 1.25, 1.05), Vector3.ZERO, "window_warm_leaded", 1.4, Color(1.06, 0.98, 0.86), LAYER_SOLID, true)
	var m_ol: OmniLight3D = OmniLight3D.new()
	m_ol.name = "HighlandMillLight"
	m_ol.position = Vector3(0.0, 2.50, 3.70)
	m_ol.light_color = Color("#FFD288")
	m_ol.light_energy = 1.60
	m_ol.omni_range = 12.0
	m_ol.shadow_enabled = false
	m.add_child(m_ol)
	_register_light(m_ol, true, 0.08, 2.1)

	_highland_windmill_rotor = Node3D.new()
	_highland_windmill_rotor.name = "HighlandWindmillRotor"
	_highland_windmill_rotor.position = Vector3(0.0, 7.95, 2.68)
	_highland_windmill_rotor.rotation_degrees.z = 18.0
	_highland_windmill_rotor.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	m.add_child(_highland_windmill_rotor)
	_mats.mark_no_batch(_highland_windmill_rotor)

	var hub: MeshInstance3D = MeshInstance3D.new()
	hub.name = "HighlandMillHub"
	hub.mesh = _mats.make_box_mesh(Vector3(0.62, 0.62, 1.02), "timber_beam_dark", 1.4, Color.WHITE)
	_highland_windmill_rotor.add_child(hub)
	for bi: int in range(4):
		var blade: Node3D = Node3D.new()
		blade.name = "HighlandMillBlade_%d" % bi
		blade.rotation_degrees.z = float(bi) * 90.0
		_highland_windmill_rotor.add_child(blade)
		var spar: MeshInstance3D = MeshInstance3D.new()
		spar.name = "BladeSpar"
		spar.mesh = _mats.make_box_mesh(Vector3(0.18, 3.45, 0.18), "timber_beam_dark", 2.0, Color.WHITE)
		spar.position = Vector3(0.0, 1.94, 0.16)
		blade.add_child(spar)
		var sail: MeshInstance3D = MeshInstance3D.new()
		sail.name = "BladeSail"
		sail.mesh = _mats.make_box_mesh(Vector3(1.00, 2.75, 0.05), "sail_cloth_cream", 2.0, Color(1.02, 0.98, 0.90))
		sail.material_override = _mats.get_world_mat("sail_cloth_cream", Vector2.ONE, Color(1.02, 0.98, 0.90), false, true)
		sail.position = Vector3(0.42, 2.15, 0.24)
		sail.rotation_degrees.y = 8.0
		blade.add_child(sail)
	_record_audit("r37_highland_windmill", "landmark", wm_pos, Vector3(5.8, 9.2, 6.4), H_T3_Y, m)


# ---------------------------------------------------------------------------
# 6. Zone 9: Cloudcliff Windbell Altar (`+26.0m`, Open Boss Arena + Sacred Arch)
# ---------------------------------------------------------------------------


func _build_r37_zone9_cloudcliff_windbell_altar() -> void:
	var g: Node3D = _make_group("R37_Zone9_CloudcliffAltar")

	# 1. Grand Two-Tier Stone Stair Ascent (`14m -> 22m -> 26m`) with Cheek Guardrails
	_mats.add_stair_flight(
		g, "R37_Cloudcliff_GrandStair_Lower",
		Vector3(0.0, H_BASE_Y, -382.00), Vector3(0.0, H_Z9_MID_Y, -394.00),
		16.0, 18, "r36_ruins_flagstone_weathered", "r36_ruins_carved_stone", 3.6, true, true
	)
	_mats.add_stair_flight(
		g, "R37_Cloudcliff_GrandStair_Upper",
		Vector3(0.0, H_Z9_MID_Y, -399.00), Vector3(0.0, H_Z9_ALTAR_Y, -406.00),
		16.0, 10, "r36_ruins_flagstone_weathered", "r36_ruins_carved_stone", 3.6, true, true
	)
	for sgn_c: float in [-1.0, 1.0]:
		_add_sloped_z_slab(
			g, "R37_Cloudcliff_LowerCheek_%d" % int(sgn_c),
			sgn_c * 8.32 - 0.30, sgn_c * 8.32 + 0.30, -382.00, -394.00,
			H_BASE_Y + 0.96, H_Z9_MID_Y + 0.96, H_BASE_Y - 0.15, H_BASE_Y - 0.15,
			"r36_ruins_carved_stone", 2.8, Color(0.92, 0.90, 0.86), LAYER_SOLID | LAYER_GUARDRAIL
		)
		_add_sloped_z_slab(
			g, "R37_Cloudcliff_UpperCheek_%d" % int(sgn_c),
			sgn_c * 8.32 - 0.30, sgn_c * 8.32 + 0.30, -399.00, -406.00,
			H_Z9_MID_Y + 0.96, H_Z9_ALTAR_Y + 0.96, H_Z9_MID_Y - 0.15, H_Z9_MID_Y - 0.15,
			"r36_ruins_carved_stone", 2.8, Color(0.92, 0.90, 0.86), LAYER_SOLID | LAYER_GUARDRAIL
		)
	_add_retaining_parapet_z(g, "R37_AltarSouthWall_W", -37.60, -8.80, -405.78, H_BASE_Y, H_Z9_ALTAR_Y)
	_add_retaining_parapet_z(g, "R37_AltarSouthWall_E",  8.80,  37.60, -405.78, H_BASE_Y, H_Z9_ALTAR_Y)
	# Seal Zone 9 MidLanding balconies (x=-16..+16, z=-398.96..-394.04) and Grand Stair cheeks with 2.20m guardrails
	for ms_sgn: float in [-1.0, 1.0]:
		var mtag: String = "W" if ms_sgn < 0.0 else "E"
		_add_split_rail_fence(g, "R37_Z9_MidOuterFence_%s" % mtag, Vector3(ms_sgn * 15.72, H_Z9_MID_Y, -398.80), Vector3(ms_sgn * 15.72, H_Z9_MID_Y, -394.20))
		var bx0: float = -15.80 if ms_sgn < 0.0 else 8.68
		var bx1: float = -8.68 if ms_sgn < 0.0 else 15.80
		_add_split_rail_fence(g, "R37_Z9_MidSouthWing_%s" % mtag, Vector3(bx0, H_Z9_MID_Y, -394.22), Vector3(bx1, H_Z9_MID_Y, -394.22))
		_add_split_rail_fence(g, "R37_Z9_MidNorthWing_%s" % mtag, Vector3(bx0, H_Z9_MID_Y, -398.78), Vector3(bx1, H_Z9_MID_Y, -398.78))
		_add_guard_line_22(g, "R37_Z9_LowerCheek_Guard22_%s" % mtag, Vector3(ms_sgn * 8.65, H_BASE_Y, -382.00), Vector3(ms_sgn * 8.65, H_Z9_MID_Y, -394.04))
		_add_guard_line_22(g, "R37_Z9_UpperCheek_Guard22_%s" % mtag, Vector3(ms_sgn * 8.65, H_Z9_MID_Y, -398.96), Vector3(ms_sgn * 8.65, H_Z9_ALTAR_Y, -406.04))

	# 2. Carved Sacred Sun-Inlay Ring around Arena Center (0.0, 26.0, -430.0) — open 20m combat radius!
	var inlay_mat: ShaderMaterial = _mats.get_world_mat("r36_ruins_carved_stone", Vector2.ONE, Color(0.96, 0.93, 0.86), false, false)
	var sun_ring: MeshInstance3D = MeshInstance3D.new()
	sun_ring.name = "R37_CloudcliffSunRing_Inlay"
	sun_ring.mesh = _foliage._build_chamfered_annulus_ring_mesh(
		Vector2(0.0, -430.0), 6.20, 7.60,
		H_Z9_ALTAR_Y - 0.04, H_Z9_ALTAR_Y + 0.022, 0.16, 12, 3.0, inlay_mat
	)
	sun_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sun_ring.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	g.add_child(sun_ring)
	_mats._register_mesh_for_batch(sun_ring, true)

	# 3. 8 Weathered Carved Stone Rune Pillars strictly outside 20m combat lane (r = 21.6m)
	for pi: int in range(8):
		var pa: float = float(pi) / 8.0 * TAU + deg_to_rad(22.5)
		var px: float = cos(pa) * 21.6
		var pz: float = -430.0 + sin(pa) * 21.6
		var p_n: Node3D = Node3D.new()
		p_n.name = "R37_AltarRunePillar_%d" % pi
		p_n.position = Vector3(px, H_Z9_ALTAR_Y, pz)
		p_n.rotation_degrees.y = -rad_to_deg(pa)
		g.add_child(p_n)
		_mats.add_solid_prop_box(p_n, "PillarPlinth", Vector3(0.0, 0.28, 0.0), Vector3(1.52, 0.56, 1.52), Vector3.ZERO, "r36_ruins_carved_stone", 2.0, Color(0.92, 0.90, 0.86), LAYER_SOLID, true)
		_mats.add_solid_prop_box(p_n, "PillarShaft", Vector3(0.0, 2.30, 0.0), Vector3(1.06, 3.60, 1.06), Vector3.ZERO, "r36_ruins_carved_stone", 2.4, Color(0.90, 0.89, 0.85), LAYER_SOLID, true)
		_mats.add_solid_prop_box(p_n, "PillarCap", Vector3(0.0, 4.24, 0.0), Vector3(1.36, 0.34, 1.36), Vector3.ZERO, "r36_ruins_carved_stone", 1.8, Color(0.96, 0.94, 0.89), LAYER_SOLID, true)
		_record_audit("r37_altar_pillar_%d" % pi, "prop", Vector3(px, H_Z9_ALTAR_Y, pz), Vector3(1.52, 4.4, 1.52), H_Z9_ALTAR_Y, p_n)

	# 4. 4 Heroic Sculpted Octagonal Stone Braziers with 1.15m Crossed Shader Flames
	var b_stone_mat: ShaderMaterial = _mats.get_world_mat("r36_ruins_carved_stone", Vector2.ONE, Color(0.92, 0.90, 0.86), false, false)
	var b_stone_mesh: ArrayMesh = _build_sculpted_octagonal_brazier_mesh(b_stone_mat)
	var b_ember_mat: ShaderMaterial = _mats.get_world_mat("r36_ruins_carved_stone", Vector2.ONE, Color(1.52, 0.54, 0.14), false, false, 2.25, Color(1.0, 0.40, 0.08))
	var b_fl_mat: ShaderMaterial = _make_r36_brazier_nova_flame_mat()
	var b_fl_mesh: ArrayMesh = _build_crossed_tapered_flame_quads_mesh(b_fl_mat)
	var b_emb_poly: Array[Vector2] = []
	for ei: int in range(8):
		var ea: float = float(ei) / 8.0 * TAU
		b_emb_poly.append(Vector2(cos(ea) * 0.45, sin(ea) * 0.45))
	var b_emb_mesh: ArrayMesh = _foliage._build_chamfered_patch_mesh(b_emb_poly, -0.02, 0.10, 0.12, 0.8, b_ember_mat)
	var altar_braziers: Array[Vector3] = [
		Vector3(-17.5, H_Z9_ALTAR_Y, -416.0),
		Vector3( 17.5, H_Z9_ALTAR_Y, -416.0),
		Vector3(-17.5, H_Z9_ALTAR_Y, -442.0),
		Vector3( 17.5, H_Z9_ALTAR_Y, -442.0),
	]
	for bi: int in range(altar_braziers.size()):
		var bp: Vector3 = altar_braziers[bi]
		var br: Node3D = Node3D.new()
		br.name = "R37_AltarBrazier_%d" % bi
		br.position = bp
		g.add_child(br)
		var bs: MeshInstance3D = MeshInstance3D.new()
		bs.name = "BrazierStone_%d" % bi
		bs.mesh = b_stone_mesh
		bs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		bs.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		br.add_child(bs)
		_mats._register_mesh_for_batch(bs, true)
		_mats.add_world_collider_box(br, "Brazier_Col", Vector3(0.0, 0.75, 0.0), Vector3(1.34, 1.50, 1.34), 0.0, LAYER_SOLID, true)

		var emb: MeshInstance3D = MeshInstance3D.new()
		emb.name = "BrazierEmberGlow_%d" % bi
		emb.mesh = b_emb_mesh
		emb.position = Vector3(0.0, 1.40, 0.0)
		emb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		emb.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		br.add_child(emb)
		_mats.mark_no_batch(emb)

		var fl: MeshInstance3D = MeshInstance3D.new()
		fl.name = "BrazierFlame_%d" % bi
		fl.mesh = b_fl_mesh
		fl.position = Vector3(0.0, 1.38, 0.0)
		fl.rotation_degrees.y = 45.0 * float(bi)
		fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fl.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		br.add_child(fl)
		_mats.mark_no_batch(fl)
		_flame_plumes.append({"node": fl, "base_pos": fl.position, "phase": float(bi) * 1.55 + 0.8})

		var bol: OmniLight3D = OmniLight3D.new()
		bol.name = "AltarBrazierLight_%d" % bi
		bol.position = Vector3(0.0, 2.25, 0.0)
		bol.light_color = Color("#FFA244")
		bol.light_energy = 2.45
		bol.omni_range = 12.5
		bol.omni_attenuation = 1.25
		bol.shadow_enabled = false
		br.add_child(bol)
		_register_light(bol, true, 0.14, float(bi) * 1.3)
		_record_audit("r37_altar_brazier_%d" % bi, "prop", bp, Vector3(1.34, 1.55, 1.34), H_Z9_ALTAR_Y, br)

	# 5. 4 Ancient Wind-Banners framing Altar Stair & North Arch (0 Z-fighting arm spacing!)
	for bni: int in range(4):
		var bx: float = -10.5 if (bni % 2 == 0) else 10.5
		var bz: float = -411.0 if bni < 2 else -445.0
		var bpost: Node3D = Node3D.new()
		bpost.name = "R37_AltarBannerPost_%d" % bni
		bpost.position = Vector3(bx, H_Z9_ALTAR_Y, bz)
		g.add_child(bpost)
		_mats.add_solid_cylinder(bpost, "BannerPole", Vector3.ZERO, 0.10, 4.10, "timber_beam_dark", 8, 2.0, Color(0.88, 0.85, 0.80), LAYER_SOLID, true)
		_mats.add_solid_prop_box(bpost, "BannerArm", Vector3(0.0, 3.92, 0.16), Vector3(0.12, 0.10, 0.34), Vector3.ZERO, "timber_beam_dark", 1.5, Color.WHITE, LAYER_SOLID, true)
		var cb0: int = bpost.get_child_count()
		_Kit30.add_pennant_banner(bpost, _mats, "R37_AltarBanner_%d" % bni, Vector3(0.0, 1.90, 0.32), 0.78, 1.94, 0.0, "teal_festival" if bni < 2 else "crimson_guild", true)
		for ci: int in range(cb0, bpost.get_child_count()):
			_rename_child_meshes_prefix(bpost.get_child(ci), "Banner_")
		_record_audit("r37_altar_banner_post_%d" % bni, "prop", Vector3(bx, H_Z9_ALTAR_Y, bz), Vector3(0.45, 4.1, 0.45), H_Z9_ALTAR_Y, bpost)

	# 6. Monumental Weathered-Stone & Oxidized-Bronze Sacred Windbell Arch at (0.0, 26.0, -448.0)
	var wb_arch: Node3D = Node3D.new()
	wb_arch.name = "R37_SacredWindbellArch"
	wb_arch.position = Vector3(0.0, H_Z9_ALTAR_Y, -448.0)
	g.add_child(wb_arch)

	var col_stone_tint: Color = Color(0.87, 0.86, 0.81)
	var bronze_tint: Color = Color(0.62, 0.49, 0.29)
	var dark_bronze_tint: Color = Color(0.36, 0.31, 0.24)
	for sgn_w: float in [-1.0, 1.0]:
		var wtag: String = "W" if sgn_w < 0.0 else "E"
		var wx: float = sgn_w * 6.20
		_mats.add_solid_prop_box(wb_arch, "ArchPlinthBase_%s" % wtag, Vector3(wx, 0.31, 0.0), Vector3(2.48, 0.62, 2.48), Vector3.ZERO, "r36_ruins_carved_stone", 2.4, col_stone_tint, LAYER_SOLID, true)
		_mats.add_solid_prop_box(wb_arch, "ArchPlinthTier_%s" % wtag, Vector3(wx, 0.79, 0.0), Vector3(2.04, 0.34, 2.04), Vector3.ZERO, "r36_ruins_carved_stone", 2.0, Color(0.89, 0.88, 0.83), LAYER_SOLID, true)
		_mats.add_solid_cylinder(wb_arch, "ArchCol_%s" % wtag, Vector3(wx, 0.96, 0.0), 0.82, 6.90, "r36_ruins_carved_stone", 8, 2.8, col_stone_tint, LAYER_SOLID, true)
		for bi_c: int in range(3):
			var cy_r: float = [1.48, 4.42, 7.36][bi_c]
			_mats.add_solid_prop_box(wb_arch, "ArchBronzeCollar_%s_%d" % [wtag, bi_c], Vector3(wx, cy_r, 0.0), Vector3(1.80, 0.24, 1.80), Vector3.ZERO, "r36_ruins_carved_stone", 1.8, dark_bronze_tint, LAYER_SOLID, true)
		_mats.add_solid_prop_box(wb_arch, "ArchCap_%s" % wtag, Vector3(wx, 8.08, 0.0), Vector3(2.38, 0.44, 2.38), Vector3.ZERO, "r36_ruins_carved_stone", 2.2, col_stone_tint, LAYER_SOLID, true)
		_record_audit("r37_windbell_arch_pillar_%s" % wtag.to_lower(), "landmark", Vector3(wx, H_Z9_ALTAR_Y, -448.0), Vector3(2.5, 8.5, 2.5), H_Z9_ALTAR_Y, wb_arch)

	# Sculpted multi-tier sanctuary lintel + swept upturned cornice wings (0 raw yellow blocks!)
	_mats.add_solid_prop_box(wb_arch, "ArchStoneArchitrave", Vector3(0.0, 8.63, 0.0), Vector3(14.80, 0.66, 2.10), Vector3.ZERO, "r36_ruins_carved_stone", 3.2, col_stone_tint, LAYER_SOLID, true)
	_mats.add_solid_prop_box(wb_arch, "ArchBronzeFrieze", Vector3(0.0, 9.18, 0.0), Vector3(13.80, 0.44, 2.26), Vector3.ZERO, "r36_ruins_carved_stone", 2.8, dark_bronze_tint, LAYER_SOLID, true)
	_mats.add_solid_prop_box(wb_arch, "ArchCrownStone", Vector3(0.0, 9.61, 0.0), Vector3(15.60, 0.42, 2.48), Vector3.ZERO, "r36_ruins_carved_stone", 3.0, Color(0.90, 0.88, 0.83), LAYER_SOLID, true)
	for sgn_e: float in [-1.0, 1.0]:
		var etag: String = "W" if sgn_e < 0.0 else "E"
		_mats.add_solid_prop_box(wb_arch, "ArchEaveWing_%s" % etag, Vector3(sgn_e * 8.10, 9.86, 0.0), Vector3(2.20, 0.34, 2.62), Vector3(0.0, 0.0, sgn_e * 12.0), "r36_ruins_carved_stone", 2.4, dark_bronze_tint, LAYER_SOLID, true)
		var cb_rib: int = wb_arch.get_child_count()
		_Kit30.add_pennant_banner(wb_arch, _mats, "R37_ArchRibbon_%s" % etag, Vector3(sgn_e * 4.35, 6.90, 0.0), 0.72, 2.45, 0.0, "crimson_guild" if sgn_e < 0.0 else "teal_festival", true)
		for ci_r: int in range(cb_rib, wb_arch.get_child_count()):
			_rename_child_meshes_prefix(wb_arch.get_child(ci_r), "Banner_")
	_mats.add_solid_prop_box(wb_arch, "ArchCenterPedestal", Vector3(0.0, 10.06, 0.0), Vector3(3.10, 0.48, 2.18), Vector3.ZERO, "r36_ruins_carved_stone", 2.0, bronze_tint, LAYER_SOLID, true)
	_mats.add_solid_prop_box(wb_arch, "ArchCenterNeck", Vector3(0.0, 10.52, 0.0), Vector3(1.55, 0.44, 1.55), Vector3.ZERO, "r36_ruins_carved_stone", 1.6, dark_bronze_tint, LAYER_SOLID, true)
	_mats.add_solid_prop_box(wb_arch, "ArchSacredFinial", Vector3(0.0, 11.06, 0.0), Vector3(0.86, 0.64, 0.86), Vector3.ZERO, "r36_ruins_carved_stone", 1.4, bronze_tint, LAYER_SOLID, true)

	# Giant 24-sided Antique-Bronze Sacred Windbell + Relief Bands + Dark Metallic Clapper & Wind-Vane
	_sacred_windbell_pivot = Node3D.new()
	_sacred_windbell_pivot.name = "SacredWindbellPivot"
	_sacred_windbell_pivot.position = Vector3(0.0, 8.28, 0.0)
	_sacred_windbell_pivot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	wb_arch.add_child(_sacred_windbell_pivot)
	_mats.mark_no_batch(_sacred_windbell_pivot)

	var bronze_bell_mat: ShaderMaterial = _mats.get_highlands_bronze_mat(false)
	var dark_bronze_mat: ShaderMaterial = _mats.get_highlands_bronze_mat(true)

	var bell_st: SurfaceTool = SurfaceTool.new()
	bell_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_emit_frustum_tier(bell_st, 0.16, 0.16, -0.96, 0.00, 12, 1.2, false, false)
	_emit_frustum_tier(bell_st, 0.96, 0.64, -1.96, -0.94, 24, 2.2, true, true)
	_emit_frustum_tier(bell_st, 1.32, 0.96, -2.76, -1.95, 24, 2.2, false, true)
	_emit_frustum_tier(bell_st, 1.48, 1.31, -3.02, -2.75, 24, 2.2, false, true)
	bell_st.generate_tangents()
	var bell_mesh: ArrayMesh = bell_st.commit()
	if bell_mesh != null and bell_mesh.get_surface_count() > 0:
		bell_mesh.surface_set_material(0, bronze_bell_mat)
	var bell_mi: MeshInstance3D = MeshInstance3D.new()
	bell_mi.name = "SacredBronzeWindbell"
	bell_mi.mesh = bell_mesh
	bell_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_sacred_windbell_pivot.add_child(bell_mi)

	var band_st: SurfaceTool = SurfaceTool.new()
	band_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_emit_frustum_tier(band_st, 1.03, 0.97, -1.90, -1.72, 24, 1.6, true, true)
	_emit_frustum_tier(band_st, 1.39, 1.31, -2.70, -2.52, 24, 1.6, true, true)
	band_st.generate_tangents()
	var band_mesh: ArrayMesh = band_st.commit()
	if band_mesh != null and band_mesh.get_surface_count() > 0:
		band_mesh.surface_set_material(0, dark_bronze_mat)
	var band_mi: MeshInstance3D = MeshInstance3D.new()
	band_mi.name = "SacredBellPatinaBands"
	band_mi.mesh = band_mesh
	band_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_sacred_windbell_pivot.add_child(band_mi)

	var clapper_st: SurfaceTool = SurfaceTool.new()
	clapper_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_emit_frustum_tier(clapper_st, 0.06, 0.06, -3.26, -2.35, 8, 1.0, true, true)
	_emit_frustum_tier(clapper_st, 0.28, 0.14, -3.52, -3.25, 12, 1.2, true, true)
	_emit_frustum_tier(clapper_st, 0.14, 0.28, -3.78, -3.52, 12, 1.2, true, true)
	clapper_st.generate_tangents()
	var clapper_mesh: ArrayMesh = clapper_st.commit()
	if clapper_mesh != null and clapper_mesh.get_surface_count() > 0:
		clapper_mesh.surface_set_material(0, dark_bronze_mat)
	var clapper_mi: MeshInstance3D = MeshInstance3D.new()
	clapper_mi.name = "SacredBronzeClapper"
	clapper_mi.mesh = clapper_mesh
	clapper_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_sacred_windbell_pivot.add_child(clapper_mi)

	var vane_mi: MeshInstance3D = MeshInstance3D.new()
	vane_mi.name = "SacredWindVanePlaque"
	vane_mi.mesh = _mats.make_box_mesh(Vector3(0.42, 0.72, 0.08), "r36_ruins_carved_stone", 1.2, bronze_tint)
	vane_mi.material_override = bronze_bell_mat
	vane_mi.position = Vector3(0.0, -4.18, 0.0)
	vane_mi.rotation_degrees.y = 24.0
	vane_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_sacred_windbell_pivot.add_child(vane_mi)

	var bell_light: OmniLight3D = OmniLight3D.new()
	bell_light.name = "SacredWindbellLight"
	bell_light.position = Vector3(0.0, 5.20, 1.60)
	bell_light.light_color = Color("#FFE2A8")
	bell_light.light_energy = 1.65
	bell_light.omni_range = 15.0
	bell_light.shadow_enabled = false
	wb_arch.add_child(bell_light)
	_register_light(bell_light, true, 0.10, 0.4)


# ---------------------------------------------------------------------------
# 7. Perimeters, Spaced Highland Pines/Cypress & MultiMesh Windbell Flowers
# ---------------------------------------------------------------------------


func _build_r37_treasure_chests_and_anchors() -> void:
	var g: Node3D = _make_group("R37_HighlandsTreasureChests")
	var specs: Array[Dictionary] = [
		{
			"id": "r37_chest_01", "name_zh": "风蚀石门补给箱",
			"pos": Vector3(16.5, H_BASE_Y, -306.0), "yaw": -135.0,
			"gold": 240, "item_id": "wind_canyon_tonic", "item_name": "风谷强效恢复药",
		},
		{
			"id": "r37_chest_02", "name_zh": "巡林哨站军需箱",
			"pos": Vector3(-18.5, H_BASE_Y, -319.5), "yaw": 55.0,
			"gold": 260, "item_id": "ranger_cloak_pin", "item_name": "翠谷巡林徽章",
		},
		{
			"id": "r37_chest_03", "name_zh": "沉水石亭秘宝箱",
			"pos": Vector3(48.0, H_PAVILION_Y + 0.025, -365.5), "yaw": 180.0,
			"gold": 320, "item_id": "emerald_spring_dew", "item_name": "翡翠清泉圣露",
		},
		{
			"id": "r37_chest_04", "name_zh": "飞瀑观澜岸边箱",
			"pos": Vector3(67.5, H_BASE_Y, -396.5), "yaw": -160.0,
			"gold": 350, "item_id": "cascade_pearl", "item_name": "云瀑鸣珠",
		},
		{
			"id": "r37_chest_05", "name_zh": "琥珀花海梯田箱",
			"pos": Vector3(-39.0, H_T2_Y, -352.0), "yaw": 35.0,
			"gold": 360, "item_id": "amber_bell_petal", "item_name": "琥珀风铃花蜜",
		},
		{
			"id": "r37_chest_06", "name_zh": "古风车磨坊藏宝箱",
			"pos": Vector3(-65.5, H_T3_Y, -382.0), "yaw": 90.0,
			"gold": 400, "item_id": "highland_gale_charm", "item_name": "高地疾风护符",
		},
		{
			"id": "r37_chest_07", "name_zh": "云崖跳台远眺箱",
			"pos": Vector3(-79.5, 22.60, -342.0), "yaw": 90.0,
			"gold": 450, "item_id": "skyward_feather_crest", "item_name": "云崖风羽纹章",
		},
		{
			"id": "r37_chest_08", "name_zh": "风神古祭坛圣遗箱",
			"pos": Vector3(16.0, H_Z9_ALTAR_Y, -445.0), "yaw": -145.0,
			"gold": 600, "item_id": "sacred_windbell_core", "item_name": "风神巨铃共鸣核心",
		},
	]

	var gold_pile_mat: ShaderMaterial = _mats.get_world_mat("plaster_warm_ochre", Vector2.ONE, Color(1.38, 1.12, 0.34), false, false, 1.45, Color(1.0, 0.84, 0.22))
	var ruby_gem_mat: ShaderMaterial = _mats.get_world_mat("plaster_warm_ochre", Vector2.ONE, Color(1.30, 0.22, 0.30), false, false, 1.65, Color(1.0, 0.20, 0.32))
	var sparkle_mat: ShaderMaterial = _mats.get_world_mat("plaster_warm_ochre", Vector2.ONE, Color(1.45, 1.28, 0.55), false, false, 1.90, Color(1.0, 0.92, 0.45))

	_r37_chest_count = 0
	for si: int in range(specs.size()):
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
		for spi: int in range(4):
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
			"cur_deg": 0.0, "target_deg": 0.0, "opened": false, "phase": float(si + 3) * 0.7,
		})
		_record_audit("treasure_" + cid, "prop", cpos, Vector3(1.0, 0.62, 0.66), cpos.y, root)
		_r37_chest_count += 1

	_npc_anchors.append({
		"id": "npc_highlands_ranger", "char_key": "guard_rain",
		"name": "高地巡林官 雷恩", "name_zh": "高地巡林官 雷恩",
		"role": "风鸣翠谷巡林哨卫", "service": "", "tier": "风鸣翠谷",
		"pos": Vector3(-7.8, H_BASE_Y, -312.5), "yaw_deg": 35.0,
		"shop_id": "", "dialogue_id": "r37_ranger_talk",
		"lines": [
			"跨过北境石关便是「风鸣翠谷与云崖高地」了！哨站篝火旁可以随时整备休息。",
			"东面是翡翠溪瀑与沉水石亭，西边三层琥珀风铃花梯田通往山顶古风车；若要挑战云崖 +26m 祭坛上的Lv.13岩石魔像，请先沿北方大石阶登上山巅！",
		],
	})

	_interact_anchors.append({
		"id": "highlands_campfire_rest", "kind": "camp_rest", "name": "高地商旅营地篝火",
		"label": "[E] 营地篝火 · 整备并恢复全队体力",
		"pos": Vector3(-10.5, H_BASE_Y, -312.2), "radius": 2.9,
		"line": "跃动的暖橙营火驱散了高地的凉风——队员们围绕篝火整备行囊，体力与灵韵渐渐充盈。",
	})
	_interact_anchors.append({
		"id": "cloudcliff_windbell_altar", "kind": "chapel_lore", "name": "云崖风神巨铃圣拱",
		"label": "[E] 瞻仰风神古铃圣拱 · 俯瞰风鸣翠谷与晨风王都",
		"pos": Vector3(0.0, H_Z9_ALTAR_Y, -444.5), "radius": 3.4,
		"line": "青铜风神巨铃在 +26m 云崖山风中发出清越悠长的共鸣！向南极目远眺：翡翠瀑布、琥珀花田、古遗址与跨海石桥尽收眼底，一直延伸至海畔的晨风王都！",
	})
