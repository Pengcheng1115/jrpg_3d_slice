extends Node3D
class_name R24HarborLowerBuilder

## Round 21 Stage C5-B: 0m River Harbor, Broad Stone Wharves, 16-Blade Waterwheel,
## 4.8m Single-Arch Bridge, Elevator Causeway, 3 Moored Sailboats, 4 Grounded 0m Buildings & Props.

const H := preload("res://scripts/round24_grand/r24_layout_helpers.gd")

const SHADER_WATER_R24 := "res://shaders/round24_grand/r24_river_harbor_water.gdshader"
const SHADER_WATER_R21 := "res://shaders/round21_expanded/river_harbor_water_r21.gdshader"

const GLB_PINE_TREE := "res://assets/voxel_r11/props/pine_tree_vox.glb"
const GLB_BARREL_FLOWERS := "res://assets/voxel_r11/props/barrel_flowers_vox.glb"
const GLB_BENCH := "res://assets/voxel_r11/props/bench_vox.glb"

var asset_load_status: Dictionary = {}
var walkable_box_specs: Array[Dictionary] = []
var guardrail_box_specs: Array[Dictionary] = []
var solid_box_specs: Array[Dictionary] = []
var prop_collider_specs: Array[Dictionary] = []
var water_audit_specs: Array[Dictionary] = []
var building_records: Array[Dictionary] = []
var audit_items: Array[Dictionary] = []
var waterwheel_pivot: Node3D = null
var sailboat_pivots: Array[Node3D] = []

var _world_root: Node3D = null
var _water_root: Node3D = null
var _quays_root: Node3D = null
var _buildings_root: Node3D = null
var _props_root: Node3D = null
var _lamps_root: Node3D = null

var _masonry_mat: Material = null
var _cobble_mat: Material = null
var _cliff_mat: Material = null
var _proc_mat: Material = null
var _water_mat: Material = null

var _st_stone: SurfaceTool = null
var _st_cobble: SurfaceTool = null
var _st_wood: SurfaceTool = null
var _st_shore_rock: SurfaceTool = null
var _st_props: SurfaceTool = null
var _st_flame_outer: SurfaceTool = null
var _st_flame_core: SurfaceTool = null

var _spec: Dictionary = {}
var _sup: H.SupportRegistry = null
var _elapsed_s: float = 0.0
var _water_y: float = -0.25
var _placed_quay_posts: Dictionary = {}
var _placed_harbor_timber_posts: Dictionary = {}


func build_terrain_and_decks(spec: Dictionary, sup: H.SupportRegistry) -> void:
	H.current_box_source = "harbor_terrain"
	_placed_quay_posts.clear()
	_placed_harbor_timber_posts.clear()
	_spec = spec
	_sup = sup
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()

	asset_load_status.clear()
	walkable_box_specs.clear()
	guardrail_box_specs.clear()
	solid_box_specs.clear()
	prop_collider_specs.clear()
	water_audit_specs.clear()
	building_records.clear()
	audit_items.clear()
	waterwheel_pivot = null
	sailboat_pivots.clear()

	_init_materials()

	_world_root = H.make_child("R21HarborLowerWorld", self)
	_water_root = H.make_child("HarborRiverWater", _world_root)
	_quays_root = H.make_child("QuaysAndArchBridge0m", _world_root)
	_buildings_root = H.make_child("HarborBuildings0m", _world_root)
	_props_root = H.make_child("HarborPropsAndBoats", _world_root)
	_lamps_root = H.make_child("HarborStreetLamps", _world_root)

	_st_stone = H.begin_st()
	_st_cobble = H.begin_st()
	_st_wood = H.begin_st()
	_st_shore_rock = H.begin_st()
	_st_props = H.begin_st()
	_st_flame_outer = H.begin_st()
	_st_flame_core = H.begin_st()

	var t0: Dictionary = (_spec.get("tiers", {}) as Dictionary).get("0m", {})
	_water_y = float(t0.get("water_y", -0.25))

	_build_river_and_harbor_basin()
	_build_0m_wharves_and_causeways(t0)
	_build_0m_arch_bridge()
	_build_0m_guardrails()
	_build_waterwheel_millrace()

	H.commit_st(_st_stone, "HarborStoneSubstructures", _quays_root, _masonry_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(_st_cobble, "HarborCobbleDecks", _quays_root, _cobble_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(_st_shore_rock, "HarborShoreRocks", _quays_root, _cliff_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)


func populate_buildings_and_props() -> void:
	H.current_box_source = "harbor_props"
	_build_0m_buildings()
	_build_0m_shop_and_props()
	_build_harbor_sailboats()
	_build_harbor_shore_trees_and_lamps()

	H.commit_st(_st_wood, "HarborTimberStructures", _quays_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(_st_props, "HarborMarketProps", _props_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	var outer_m := StandardMaterial3D.new()
	outer_m.vertex_color_use_as_albedo = true
	outer_m.vertex_color_is_srgb = false
	outer_m.emission_enabled = true
	outer_m.emission = Color("#FFA030")
	outer_m.emission_energy_multiplier = 3.0
	H.commit_st(_st_flame_outer, "HarborLampHalos", _lamps_root, outer_m, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)
	var core_m := StandardMaterial3D.new()
	core_m.vertex_color_use_as_albedo = true
	core_m.vertex_color_is_srgb = false
	core_m.emission_enabled = true
	core_m.emission = Color("#FFF4B8")
	core_m.emission_energy_multiplier = 4.5
	H.commit_st(_st_flame_core, "HarborLampCores", _lamps_root, core_m, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)
	# Append any building foundation/plinth/stilt masonry added during populate_buildings_and_props
	H.commit_st(_st_stone, "HarborBuildingFoundations", _buildings_root, _masonry_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)


func update_animations(dt: float) -> void:
	_elapsed_s += dt
	if _water_mat is ShaderMaterial and _elapsed_s > 0.0:
		(_water_mat as ShaderMaterial).set_shader_parameter("u_anim_time", _elapsed_s)
	if waterwheel_pivot != null:
		waterwheel_pivot.rotate_z(deg_to_rad(-22.0) * dt)
	for bi in range(sailboat_pivots.size()):
		var boat := sailboat_pivots[bi]
		if boat != null:
			var phase := _elapsed_s * 1.15 + float(bi) * 1.9
			boat.position.y = _water_y + sin(phase) * 0.05
			boat.rotation_degrees.z = sin(phase * 0.85) * 1.4
			boat.rotation_degrees.x = cos(phase * 0.65) * 0.8


func set_world_visible(vis: bool) -> void:
	if _world_root != null:
		_world_root.visible = vis


func _init_materials() -> void:
	_proc_mat = H.VoxelTownBuilderScript.get_shared_procedural_vc_material()
	_masonry_mat = H.create_masonry_material()
	_cliff_mat = H.create_cliff_sandstone_material()
	_cobble_mat = H.create_cobble_material(Vector2(999.0, 999.0), -999.0)

	var wsh := load(SHADER_WATER_R24) as Shader
	if wsh == null:
		wsh = load(SHADER_WATER_R21) as Shader
	if wsh != null:
		var wm := ShaderMaterial.new()
		wm.shader = wsh
		wm.set_shader_parameter("u_anim_time", -1.0)
		_water_mat = wm
	else:
		var fallback := StandardMaterial3D.new()
		fallback.albedo_color = Color("#1F4F5A")
		fallback.roughness = 0.2
		_water_mat = fallback


func _build_river_and_harbor_basin() -> void:
	# Dark riverbed below water plane spanning past the 265m horizon panorama so zero sea edge shows from +46m
	H._add_box(_st_shore_rock, Vector3(610.0, 0.8, 600.0), Vector3(-10.0, -3.0, -5.0), 0.0, Color("#24201C"))
	solid_box_specs.append({"id": "HarborRiverbedFloor", "tier": "0m", "shape": "box", "pos": Vector3(-10.0, -3.0, -5.0), "size": Vector3(610.0, 0.8, 600.0), "yaw": 0.0, "register_entity": false})
	_sup.add_box("HarborRiverbedFloor", Vector3(-10.0, -3.0, -5.0), Vector3(610.0, 0.8, 600.0), 0.0)

	# Continuous river + open bay surface mesh at Y = -0.25m covering entire panorama radius
	var st_w := H.begin_st()
	var x0 := -315.0
	var x1 := 295.0
	var z0 := -305.0
	var z1 := 295.0
	var cols := 64
	var rows := 64
	for r in range(rows):
		var tz0 := float(r) / float(rows)
		var tz1 := float(r + 1) / float(rows)
		var za := lerpf(z0, z1, tz0)
		var zb := lerpf(z0, z1, tz1)
		for c in range(cols):
			var tx0 := float(c) / float(cols)
			var tx1 := float(c + 1) / float(cols)
			var xa := lerpf(x0, x1, tx0)
			var xb := lerpf(x0, x1, tx1)
			var p00 := Vector3(xa, _water_y, za)
			var p10 := Vector3(xb, _water_y, za)
			var p11 := Vector3(xb, _water_y, zb)
			var p01 := Vector3(xa, _water_y, zb)
			st_w.set_normal(Vector3.UP)
			st_w.set_color(Color("#245966").srgb_to_linear())
			st_w.set_uv(Vector2(tx0, tz0)); st_w.add_vertex(p00)
			st_w.set_uv(Vector2(tx1, tz0)); st_w.add_vertex(p10)
			st_w.set_uv(Vector2(tx1, tz1)); st_w.add_vertex(p11)
			st_w.set_uv(Vector2(tx0, tz0)); st_w.add_vertex(p00)
			st_w.set_uv(Vector2(tx1, tz1)); st_w.add_vertex(p11)
			st_w.set_uv(Vector2(tx0, tz1)); st_w.add_vertex(p01)
	H.commit_st(st_w, "HarborRiverWaterMesh", _water_root, _water_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)

	_sup.add_box("HarborRiverWaterPlane", Vector3(-10.0, _water_y - 0.15, -5.0), Vector3(610.0, 0.30, 600.0), 0.0, true)
	water_audit_specs.append({"id": "WaterAuditPlane", "pos": Vector3(-10.0, _water_y - 0.15, -5.0), "size": Vector3(610.0, 0.30, 600.0), "yaw": 0.0})

	# Scattered sandstone shoreline boulders along West bank & North harbor channel
	var boulders: Array[Array] = [
		[Vector3(-64.5, -0.35, 32.0), Vector3(7.5, 4.2, 12.0), 18.0, Color("#987758")],
		[Vector3(-63.0, -0.25, 16.5), Vector3(8.5, 4.6, 10.5), -14.0, Color("#8E6E50")],
		[Vector3(-30.0, -1.65, 17.0), Vector3(2.8, 1.5, 6.2), 0.0, Color("#7A6855")],
		[Vector3(44.5, -0.15, 24.5), Vector3(9.5, 5.0, 12.5), -22.0, Color("#967556")],
		[Vector3(43.0, 0.15, 12.0), Vector3(11.0, 6.2, 10.0), 12.0, Color("#8C6C5F")],
		[Vector3(24.0, -0.95, 10.8), Vector3(9.0, 2.2, 3.6), 0.0, Color("#7E6B58")],
	]
	for br in boulders:
		var bpos := br[0] as Vector3
		var bsz := br[1] as Vector3
		H._add_box(_st_shore_rock, bsz, bpos, float(br[2]), br[3] as Color)
		_sup.add_box("ShoreBoulder_%d" % roundi(bpos.x), bpos, bsz, float(br[2]))
		solid_box_specs.append({"id": "HarborShoreBoulder_%d_%d" % [roundi(bpos.x), roundi(bpos.z)], "tier": "0m", "shape": "box", "pos": bpos, "size": bsz, "yaw": float(br[2]), "register_entity": false})


func _build_0m_wharves_and_causeways(t0: Dictionary) -> void:
	var decks: Array = t0.get("walkable_decks", []) as Array
	for d_raw in decks:
		var dk := d_raw as Dictionary
		var did := str(dk.get("id", ""))
		if did.begins_with("ArchBridge0m") and did == "ArchBridge0mDeck":
			continue
		var y_top := float(dk.get("y", 0.25))
		var mat_kind := str(dk.get("material", "stone"))
		if dk.has("x0"):
			var x0 := float(dk["x0"])
			var x1 := float(dk["x1"])
			var z0 := float(dk["z0"])
			var z1 := float(dk["z1"])
			if did == "ElevHall0m":
				_build_elev_hall_0m(x0, x1, z0, z1, y_top)
				continue
			var w := x1 - x0
			var d := z1 - z0
			var cx := (x0 + x1) * 0.5
			var cz := (z0 + z1) * 0.5
			if mat_kind == "timber":
				# Heavy timber wharf deck + seawall foundation pilings stopping cleanly beneath deck plank
				var vis_z0 := maxf(z0, 14.52) if did == "Causeway0mElev" else z0
				var vis_z1 := minf(z1, 19.68) if did == "Causeway0mElev" else z1
				var vis_d := maxf(0.4, vis_z1 - vis_z0)
				var vis_cz := (vis_z0 + vis_z1) * 0.5
				H._add_box(_st_wood, Vector3(w, 0.34, vis_d), Vector3(cx, y_top - 0.17, vis_cz), 0.0, Color("#8A623B"))
				H._add_box(_st_wood, Vector3(0.16, 0.14, vis_d), Vector3(x0 - 0.08, y_top - 0.11, vis_cz), 0.0, Color("#6D4B2B"))
				H._add_box(_st_wood, Vector3(0.16, 0.14, vis_d), Vector3(x1 + 0.08, y_top - 0.11, vis_cz), 0.0, Color("#6D4B2B"))
				var pile_top := y_top - 0.36
				var pile_bot := -2.55
				var pile_h := maxf(0.4, pile_top - pile_bot)
				var pile_cy := (pile_top + pile_bot) * 0.5
				var pz := vis_z0 + 0.7
				while pz <= vis_z1 - 0.4:
					for px in [x0 + 0.35, x1 - 0.35]:
						H._add_box(_st_wood, Vector3(0.42, pile_h, 0.42), Vector3(px, pile_cy, pz), 0.0, Color("#563A20"))
					pz += 2.6
				walkable_box_specs.append({"id": did, "pos": Vector3(cx, y_top - 0.17, cz), "size": Vector3(w, 0.34, d), "yaw": 0.0})
				_sup.add_box(did, Vector3(cx, y_top - 0.17, cz), Vector3(w, 0.34, d), 0.0)
			else:
				var deep_bot := -2.66 if did == "WestWharfMillTerrace" else (-2.72 if did == "EastQuayWaterfrontSE" else -2.60)
				var vis_x0 := maxf(x0, -27.98) if did == "ArchBridge0mApronW" else x0
				var vis_x1 := minf(x1, -14.02) if did == "ArchBridge0mApronE" else x1
				var vis_w := maxf(0.30, vis_x1 - vis_x0)
				var vis_cx := (vis_x0 + vis_x1) * 0.5
				var stone_h := (y_top - 0.18) - deep_bot
				H._add_box(_st_stone, Vector3(vis_w, stone_h, d), Vector3(vis_cx, (y_top - 0.18 + deep_bot) * 0.5, cz), 0.0, Color("#8E7F6B"))
				H._add_box(_st_cobble, Vector3(vis_w, 0.18, d), Vector3(vis_cx, y_top - 0.09, cz), 0.0, Color("#AFA18B"))
				# Crisp stone quay coping rim tucked on outer faces only (skips internal WestWharf join z=25.0 and Causeway mouth)
				if absf(z0 - 25.0) > 0.2 and not did.begins_with("ArchBridge0mApron"):
					if did == "EastQuayWaterfrontSE":
						H._add_box(_st_stone, Vector3(11.35, 0.22, 0.28), Vector3(25.72, y_top - 0.14, z0 - 0.14), 0.0, Color("#B9AB95"))
						H._add_box(_st_stone, Vector3(2.35, 0.22, 0.28), Vector3(37.78, y_top - 0.14, z0 - 0.14), 0.0, Color("#B9AB95"))
					else:
						H._add_box(_st_stone, Vector3(vis_w - 0.06, 0.22, 0.28), Vector3(vis_cx, y_top - 0.14, z0 - 0.14), 0.0, Color("#B9AB95"))
				if absf(z1 - 25.0) > 0.2 and not did.begins_with("ArchBridge0mApron"):
					H._add_box(_st_stone, Vector3(vis_w - 0.06, 0.22, 0.28), Vector3(vis_cx, y_top - 0.14, z1 + 0.14), 0.0, Color("#B9AB95"))
				walkable_box_specs.append({"id": did, "pos": Vector3(cx, y_top - 0.50, cz), "size": Vector3(w, 1.0, d), "yaw": 0.0})
				_sup.add_box(did, Vector3(cx, (y_top + deep_bot) * 0.5, cz), Vector3(w, y_top - deep_bot, d), 0.0)
			audit_items.append({"id": did, "category": "deck_0m", "tier": "0m", "pos": Vector3(cx, y_top, cz), "size": Vector3(w, 0.4, d), "yaw": 0.0, "sample_mode": "corners_and_center", "allow_water": false})


func _build_elev_hall_0m(x0: float, x1: float, z0: float, z1: float, y_top: float) -> void:
	# Shaft occupies X=[31.95..36.05], Z=[9.95..14.05]; pit base sits cleanly below car (-0.07)
	var deep_bot := -2.5
	var shaft_pit_top := -0.07
	var pit_h := shaft_pit_top - deep_bot
	H._add_box(_st_stone, Vector3(x1 - x0, pit_h, z1 - z0), Vector3((x0 + x1) * 0.5, (shaft_pit_top + deep_bot) * 0.5, (z0 + z1) * 0.5), 0.0, Color("#7D705E"))
	# Side timber aprons & South threshold deck flush at y_top = 0.25
	var wings: Array[Array] = [
		["ElevHall0m_W", Vector3((x0 + 31.95) * 0.5, y_top - 0.16, (z0 + z1) * 0.5), Vector3(31.95 - x0, 0.32, z1 - z0)],
		["ElevHall0m_E", Vector3((36.05 + x1) * 0.5, y_top - 0.16, (z0 + z1) * 0.5), Vector3(x1 - 36.05, 0.32, z1 - z0)],
		["ElevHall0m_S", Vector3(34.0, y_top - 0.16, (14.05 + z1) * 0.5), Vector3(4.10, 0.32, z1 - 14.05)],
	]
	for w in wings:
		var p := w[1] as Vector3
		var sz := w[2] as Vector3
		if sz.x <= 0.05 or sz.z <= 0.05:
			continue
		H._add_box(_st_wood, sz, p, 0.0, Color("#88603A"))
		walkable_box_specs.append({"id": str(w[0]), "pos": p, "size": sz, "yaw": 0.0})
		_sup.add_box(str(w[0]), p, sz, 0.0)


func _build_0m_arch_bridge() -> void:
	# Layout spec: p0=[-28.0, 0.25, 35.0] -> p1=[-14.0, 0.25, 35.0], width=4.8, arch_height=1.65
	var x0 := -28.0
	var x1 := -14.0
	var cz := 35.0
	var w := 4.8
	var y_end := 0.25
	var arch_h := 1.65
	var segs := 14

	# Stone bridge abutments at both ends extending deep into riverbed (-2.75), top cleanly below arch curb
	for ax in [x0 - 0.4, x1 + 0.4]:
		H._add_box(_st_stone, Vector3(1.42, 2.75, w + 0.30), Vector3(ax, -1.375, cz), 0.0, Color("#8F7F6B"))
		_sup.add_box("Bridge0mAbut_%d" % roundi(ax), Vector3(ax, -1.375, cz), Vector3(1.42, 2.75, w + 0.30), 0.0)

	for i in range(segs):
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var xa := lerpf(x0, x1, t0)
		var xb := lerpf(x0, x1, t1)
		var xm := (xa + xb) * 0.5
		var ya := y_end + sin(t0 * PI) * arch_h
		var yb := y_end + sin(t1 * PI) * arch_h
		var ym := (ya + yb) * 0.5
		var dx := xb - xa
		var dy := yb - ya
		var slen := maxf(0.1, sqrt(dx * dx + dy * dy) - 0.004)
		var pitch := rad_to_deg(atan2(dy, dx))
		var b := Basis(Vector3.FORWARD, deg_to_rad(-pitch))

		# Arch deck top cobble + underside stone voussoirs
		H._add_box_basis(_st_cobble, Vector3(slen, 0.24, w), Vector3(xm, ym - 0.12, cz), b, Color("#B4A58E"))
		H._add_box_basis(_st_stone, Vector3(slen, 0.62, w - 0.16), Vector3(xm, ym - 0.55, cz), b, Color("#8E7F6B"))

		# Side stone parapet curbs & coping strictly above deck top with clean voussoir joints
		var curb_len := maxf(0.08, slen * 0.90)
		for sz_side in [-w * 0.5 + 0.22, w * 0.5 - 0.22]:
			H._add_box_basis(_st_stone, Vector3(curb_len, 0.84, 0.36), Vector3(xm, ym + 0.44, cz + sz_side), b, Color("#A89A84"))
			H._add_box_basis(_st_stone, Vector3(curb_len, 0.14, 0.44), Vector3(xm, ym + 0.93, cz + sz_side), b, Color("#C6B9A3"))

		walkable_box_specs.append({"id": "ArchBridge0mSeg_%d" % i, "pos": Vector3(xm, ym - 0.18, cz), "size": Vector3(slen, 0.36, w - 0.5), "yaw": 0.0, "basis": b})
		_sup.add_box("ArchBridge0mSup_%d" % i, Vector3(xm, ym - 0.25, cz), Vector3(slen, 0.50, w), 0.0)
		for sz_side in [-w * 0.5 + 0.22, w * 0.5 - 0.22]:
			guardrail_box_specs.append({"id": "Bridge0mRail_%d_%d" % [i, roundi(sz_side)], "pos": Vector3(xm, ym + 1.05, cz + sz_side), "size": Vector3(slen, 2.2, 0.42), "yaw": 0.0})
		if i in [0, 4, 7, 10, 13]:
			audit_items.append({"id": "ArchBridge0mSeg_%d" % i, "category": "bridge_0m", "tier": "0m", "pos": Vector3(xm, ym, cz), "size": Vector3(slen * 0.8, 0.4, w - 0.6), "yaw": 0.0, "sample_mode": "center", "allow_water": false})

	audit_items.append({"id": "Bridge0mAbut_W", "category": "bridge_0m_abut", "tier": "0m", "pos": Vector3(x0 - 0.4, -2.75, cz), "size": Vector3(1.5, 3.0, w), "yaw": 0.0, "sample_mode": "foundation_bottom", "cast_from_y": -1.2, "allow_water": true})
	audit_items.append({"id": "Bridge0mAbut_E", "category": "bridge_0m_abut", "tier": "0m", "pos": Vector3(x1 + 0.4, -2.75, cz), "size": Vector3(1.5, 3.0, w), "yaw": 0.0, "sample_mode": "foundation_bottom", "cast_from_y": -1.2, "allow_water": true})


func _build_0m_guardrails() -> void:
	# WestWharfMain [-59..-28, 25..44] & WestWharfMillTerrace [-59..-31, 14..25]
	# Open bridge apron at X=-28, Z=32.4..37.6; open internal join at Z=25, X=-59..-31
	var stone_rails: Array[Array] = [
		["WestWharf_W", Vector2(-58.8, 14.2), Vector2(-58.8, 43.8), 0.25],
		["WestWharf_S", Vector2(-58.8, 43.8), Vector2(-28.2, 43.8), 0.25],
		["WestWharf_E_S", Vector2(-28.2, 37.7), Vector2(-28.2, 43.8), 0.25],
		["WestWharf_E_N", Vector2(-28.2, 25.2), Vector2(-28.2, 32.3), 0.25],
		["WestMill_E_N", Vector2(-31.2, 14.2), Vector2(-31.2, 17.5), 0.25],
		["WestMill_E_S", Vector2(-31.2, 21.5), Vector2(-31.2, 25.0), 0.25],
		["WestMill_N", Vector2(-58.8, 14.2), Vector2(-31.2, 14.2), 0.25],
		# EastQuayMainPlaza [-14..20, 22.5..45.5]
		# Leave open X=-14 at Z=24.7..27.7 (Stair_0m_6m) and Z=32.4..37.6 (ArchBridge0mApronE)
		["EastQuay_W_N", Vector2(-13.42, 22.7), Vector2(-13.42, 24.6), 0.25],
		["EastQuay_W_Mid", Vector2(-13.78, 27.8), Vector2(-13.78, 32.3), 0.25],
		["EastQuay_W_S", Vector2(-13.78, 37.7), Vector2(-13.78, 45.3), 0.25],
		["EastQuay_N", Vector2(-13.42, 22.7), Vector2(19.78, 22.7), 0.25],
		["EastQuay_S", Vector2(-13.78, 45.3), Vector2(19.78, 45.3), 0.25],
		["EastQuay_E_S", Vector2(19.78, 32.1), Vector2(19.78, 45.3), 0.25],
		# EastQuayWaterfrontSE [20..39, 20..32] (open West Z=22.5..32.0 -> EastQuayMainPlaza; open North X=31.6..36.4 -> Causeway0mElev)
		["EastSE_W_Moat", Vector2(20.12, 20.2), Vector2(20.12, 22.2), 0.25],
		["EastSE_N_W", Vector2(20.12, 20.2), Vector2(31.5, 20.2), 0.25],
		["EastSE_N_E", Vector2(36.5, 20.2), Vector2(38.78, 20.2), 0.25],
		["EastSE_E", Vector2(38.78, 20.2), Vector2(38.78, 31.78), 0.25],
		["EastSE_S", Vector2(20.25, 31.78), Vector2(38.78, 31.78), 0.25],
	]
	for sr in stone_rails:
		_build_quay_parapet(str(sr[0]), sr[1] as Vector2, sr[2] as Vector2, float(sr[3]))

	# Open timber safety balustrade over millrace canal mouth (Z=25.0, X=-31..-28) so flowing channel & waterwheel stay clearly visible
	_build_timber_quay_rail("WestMill_CanalRail", Vector3(-30.90, 0.25, 25.0), Vector3(-28.5, 0.25, 25.0))

	# Causeway0mElev [31.6..36.4, 14.0..20.5] timber handrails (keep elev_call_0 at 32.1, 15.8 accessible inside X=31.7)
	_build_timber_quay_rail("Causeway0m_W", Vector3(31.72, 0.25, 14.3), Vector3(31.72, 0.25, 19.9))
	_build_timber_quay_rail("Causeway0m_E", Vector3(36.28, 0.25, 14.3), Vector3(36.28, 0.25, 19.9))
	_build_timber_quay_rail("ElevHall0m_W", Vector3(30.35, 0.25, 10.0), Vector3(30.35, 0.25, 14.3))
	_build_timber_quay_rail("ElevHall0m_E", Vector3(37.65, 0.25, 10.0), Vector3(37.65, 0.25, 14.3))
	_build_timber_quay_rail("ElevHall0m_N", Vector3(30.35, 0.25, 10.0), Vector3(37.65, 0.25, 10.0))


func _build_quay_parapet(rid: String, a: Vector2, b: Vector2, y_base: float) -> void:
	var seg := b - a
	var slen := seg.length()
	if slen < 0.2:
		return
	var yaw := rad_to_deg(atan2(-seg.y, span_x_safe(seg.x)))
	var mid := (a + b) * 0.5
	var bays := maxi(1, int(round(slen / 2.8)))
	# Low curb + mooring bollards + top wood coping bar strictly between deduplicated stone posts
	var rail_len := maxf(0.10, slen - 0.34)
	H._add_box_local(_st_stone, Vector3(rail_len, 0.26, 0.28), Vector3(mid.x, y_base + 0.13, mid.y), yaw, Color("#A49681"))
	H._add_box_local(_st_wood, Vector3(rail_len, 0.12, 0.14), Vector3(mid.x, y_base + 0.88, mid.y), yaw, Color("#6D4A2A"))
	for i in range(bays + 1):
		var pp := a.lerp(b, float(i) / float(bays))
		var pkey := "%d_%d_%d" % [roundi(pp.x * 10.0), roundi(y_base * 10.0), roundi(pp.y * 10.0)]
		if not _placed_quay_posts.has(pkey):
			_placed_quay_posts[pkey] = true
			H._add_box_local(_st_stone, Vector3(0.34, 1.06, 0.34), Vector3(pp.x, y_base + 0.49, pp.y), yaw, Color("#B4A691"))
			H._add_box_local(_st_stone, Vector3(0.42, 0.14, 0.42), Vector3(pp.x, y_base + 1.09, pp.y), yaw, Color("#CBBFA9"))
	guardrail_box_specs.append({"id": rid, "pos": Vector3(mid.x, y_base + 1.05, mid.y), "size": Vector3(slen + 0.2, 2.2, 0.38), "yaw": yaw})


func span_x_safe(x: float) -> float:
	return x


func _build_timber_quay_rail(rid: String, p0: Vector3, p1: Vector3) -> void:
	var span := p1 - p0
	var slen := Vector2(span.x, span.z).length()
	var yaw := rad_to_deg(atan2(-span.z, span.x))
	var mid := (p0 + p1) * 0.5
	var bar_len := maxf(0.10, slen - 0.18)
	H._add_box_local(_st_wood, Vector3(bar_len, 0.12, 0.12), mid + Vector3(0.0, 0.96, 0.0), yaw, Color("#885D36"))
	H._add_box_local(_st_wood, Vector3(bar_len, 0.10, 0.10), mid + Vector3(0.0, 0.52, 0.0), yaw, Color("#734C2A"))
	var posts := maxi(2, int(round(slen / 2.2)))
	for pi in range(posts + 1):
		var pp := p0.lerp(p1, float(pi) / float(posts))
		var pkey := "%d_%d_%d" % [roundi(pp.x * 10.0), roundi(p0.y * 10.0), roundi(pp.z * 10.0)]
		if not _placed_harbor_timber_posts.has(pkey):
			_placed_harbor_timber_posts[pkey] = true
			H._add_box_local(_st_wood, Vector3(0.18, 1.10, 0.18), pp + Vector3(0.0, 0.51, 0.0), yaw, Color("#56381F"))
	guardrail_box_specs.append({"id": rid, "pos": mid + Vector3(0.0, 1.1, 0.0), "size": Vector3(slen + 0.18, 2.2, 0.24), "yaw": yaw})


func _build_waterwheel_millrace() -> void:
	# Layout spec: waterwheel_0m center (-29.8, 2.55, 19.5), outer_radius_m 2.65, width 1.65, 16 blades
	var ww: Dictionary = (_spec.get("landmarks", {}) as Dictionary).get("waterwheel_0m", {})
	var c := Vector3(float(ww.get("x", -29.8)), float(ww.get("y", 2.55)), float(ww.get("z", 19.5)))
	var blade_r := float(ww.get("outer_radius_m", 2.65))
	var wheel_w := float(ww.get("width_m", 1.65))
	var n_blades := int(ww.get("blade_count", 16))

	# Stone outer bearing pier tucked cleanly on east channel bank (-28.15, Z=19.5) leaving open millrace water underneath wheel
	H._add_box(_st_stone, Vector3(0.95, 5.4, 1.45), Vector3(-28.15, 0.1, c.z), 0.0, Color("#8D7E6A"))
	_sup.add_box("WaterwheelOuterPier", Vector3(-28.15, 0.1, c.z), Vector3(0.95, 5.4, 1.45), 0.0)
	solid_box_specs.append({"id": "WaterwheelOuterPier", "tier": "0m", "shape": "box", "pos": Vector3(-28.15, 0.1, c.z), "size": Vector3(0.95, 5.4, 1.45), "yaw": 0.0, "register_entity": false})
	audit_items.append({"id": "WaterwheelOuterPier", "category": "landmark_support", "tier": "0m", "pos": Vector3(-28.15, -2.6, c.z), "size": Vector3(0.95, 5.4, 1.45), "yaw": 0.0, "sample_mode": "center", "allow_water": false})
	# Turbulent millrace water foam bands directly under spinning wheel paddles
	H._add_box(_st_props, Vector3(2.8, 0.08, 7.5), Vector3(c.x, _water_y + 0.03, c.z + 1.2), 0.0, Color("#7FE0EA"))
	H._add_box(_st_props, Vector3(1.8, 0.10, 4.2), Vector3(c.x, _water_y + 0.06, c.z + 0.6), 0.0, Color("#D6F8FC"))

	# Timber overhead flume sluice connecting harbor_mill (-34.2) to wheel top (X = -29.8) clear of paddle tips & axle
	H._add_box(_st_wood, Vector3(4.8, 0.42, 1.35), Vector3(-32.2, c.y + blade_r + 0.62, c.z), 0.0, Color("#6C5828"))
	H._add_box(_st_wood, Vector3(0.38, c.y + 0.5, 0.38), Vector3(-31.15, (c.y + 0.5) * 0.5 - 0.1, c.z), 0.0, Color("#56381F"))

	# Rotating 16-blade Route A timber & iron waterwheel (rotates around X axis if parallel to channel Z)
	# Wait: millrace canal runs N-S (X in [-31..-28]), so river water flows along +Z/-Z!
	# Therefore wheel disc faces E-W (X-axis axle), meaning Z-Y plane wheel rotates around X or rotates in X-Y?
	# If axle connects West (-31.15) to East (-28.45), axle axis is X! Look at Z=19.5 flowing N->S along Z:
	# Actually let's check c3: c3 rotated waterwheel around Z or X; here axle runs along X (-31.15 to -28.45) OR along Z!
	#Wait: layout_spec has wheel yaw=0, wheel spans Z=[19.5-2.65..19.5+2.65], thickness along X = 1.65m?
	# Check: X=-31.0 (WestWharfMillTerrace east wall) to X=-28.0 (open channel width 3.0m), wheel center X=-29.8!
	# Yes! Gap in X is 3.0m (-31 to -28), so wheel thickness 1.65m sits along X (-30.625..-28.975) and rim/blades span 2*2.65=5.3m along Z!
	# Therefore wheel rotates in the Y-Z plane around the X axis! Wait: let's match update_animations!
	# If we build the wheel in local XY plane (axle along Z) OR build in local YZ plane (axle along X) ->
	# If we build wheel in local XY plane and set rotation_degrees.y = 90.0 on a parent frame, rotating child pivot.rotate_z(-22*dt) spins cleanly in world YZ plane!
	var wheel_frame := H.make_child("Waterwheel0mFrame", _quays_root)
	wheel_frame.position = c
	wheel_frame.rotation_degrees.y = 90.0
	waterwheel_pivot = H.make_child("Waterwheel0mPivot", wheel_frame)

	var st_ww := H.begin_st()
	H.current_box_offset = c
	H.current_box_basis = wheel_frame.transform.basis
	# Heavy iron-banded timber axle extending across channel (-31.2 to -28.45 in world X -> +/- 1.4m local Z)
	H._add_box_local(st_ww, Vector3(0.46, 0.46, 2.95), Vector3.ZERO, 0.0, Color("#4D321C"))
	H._add_box_local(st_ww, Vector3(0.54, 0.54, 0.16), Vector3(0.0, 0.0, 1.15), 0.0, Color("#3B3E44"))
	H._add_box_local(st_ww, Vector3(0.54, 0.54, 0.16), Vector3(0.0, 0.0, -1.15), 0.0, Color("#3B3E44"))

	var rim_r := blade_r - 0.18
	var seg_len := (2.0 * PI * (rim_r - 0.12) / float(n_blades)) - 0.008
	for bi in range(n_blades):
		var ang := float(bi) / float(n_blades) * TAU
		var ca := cos(ang)
		var sa := sin(ang)
		var b_ang := Basis(Vector3.BACK, ang)
		# Double shroud rings (front & back of 1.65m wheel width)
		for sz_rim in [-wheel_w * 0.42, wheel_w * 0.42]:
			var rim_pos := Vector3(ca * rim_r, sa * rim_r, sz_rim)
			H._add_box_basis(st_ww, Vector3(0.24, seg_len, 0.16), rim_pos, b_ang, Color("#734D2A"))
		# Spokes every second blade
		if bi % 2 == 0:
			for sz_rim in [-wheel_w * 0.42, wheel_w * 0.42]:
				H._add_box_basis(st_ww, Vector3(rim_r * 0.88, 0.16, 0.12), Vector3(ca * rim_r * 0.48, sa * rim_r * 0.48, sz_rim), b_ang, Color("#5E3D20"))
		# Wide wooden paddle bucket protruding outward to 3.00m so tips plunge deeply into foaming millrace water (-0.25m)
		var pad_r := blade_r + 0.22
		H._add_box_basis(st_ww, Vector3(0.68, 0.14, wheel_w), Vector3(ca * pad_r, sa * pad_r, 0.0), b_ang, Color("#8D5F36"))
	H.current_box_offset = Vector3.ZERO
	H.current_box_basis = Basis.IDENTITY
	H.commit_st(st_ww, "Waterwheel16BladeMesh", waterwheel_pivot, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)

	solid_box_specs.append({"id": "Waterwheel0mCollider", "tier": "0m", "shape": "box", "pos": c, "size": Vector3(wheel_w + 0.3, blade_r * 2.0, blade_r * 2.0), "yaw": 0.0, "register_entity": true})
	audit_items.append({"id": "waterwheel_0m", "category": "landmark", "tier": "0m", "pos": Vector3(c.x, -0.25, c.z), "size": Vector3(wheel_w, 0.5, 2.0), "yaw": 0.0, "sample_mode": "center", "allow_water": true})


func _build_0m_buildings() -> void:
	var buildings: Array = _spec.get("buildings", []) as Array
	for b_raw in buildings:
		var bspec := b_raw as Dictionary
		if str(bspec.get("tier", "")) != "0m":
			continue
		var rec := H.place_r21_building(_buildings_root, bspec, _sup, _st_stone, _st_wood, solid_box_specs, audit_items)
		var bid := str(rec["id"])
		building_records.append(rec)
		asset_load_status[bid] = bool(rec["loaded"])


func _build_0m_shop_and_props() -> void:
	# 0m Shop Stall (harbor_awning0_item from layout_spec_r21.json)
	var shops: Array = (_spec.get("interactions", {}) as Dictionary).get("shops", []) as Array
	for s_raw in shops:
		var shop := s_raw as Dictionary
		if str(shop.get("tier", "")) != "0m":
			continue
		var awning := H.build_walkable_shop_awning(_st_wood, shop, prop_collider_specs, audit_items)
		_props_root.add_child(awning)

	# Grounded crate & barrel clusters around Harbor Wharves & East Quay
	var crate_spots: Array[Array] = [
		[Vector3(-44.5, 0.25, 29.5), 14.0],
		[Vector3(-34.8, 0.25, 27.8), -20.0],
		[Vector3(-33.5, 0.25, 39.2), 18.0],
		[Vector3(-9.8, 0.25, 41.0), -12.0],
		[Vector3(6.8, 0.25, 39.8), 22.0],
		[Vector3(17.2, 0.25, 39.5), -16.0],
		[Vector3(24.5, 0.25, 27.8), 10.0],
		[Vector3(35.8, 0.25, 27.2), -26.0],
	]
	for ci in range(crate_spots.size()):
		var cs := crate_spots[ci] as Array
		H.add_crate_barrel_cluster(_st_props, cs[0] as Vector3, float(cs[1]), "0m", "HarborCrate_%d" % ci, prop_collider_specs, audit_items)

	# Flower barrels around West Inn & Harbor Shops
	var flowers: Array[Vector3] = [
		Vector3(-47.4, 0.25, 28.1), Vector3(-56.8, 0.25, 29.0),
		Vector3(-6.2, 0.25, 31.8), Vector3(3.4, 0.25, 30.8),
		Vector3(16.2, 0.25, 24.5), Vector3(28.5, 0.25, 21.8),
	]
	for fi in range(flowers.size()):
		var fp := flowers[fi]
		H.place_prop_glb(GLB_BARREL_FLOWERS, "HarborFlowerBarrel_%d" % fi, fp, float(fi) * 42.0, 1.0, _props_root, true)
		prop_collider_specs.append({"id": "HarborFlowerBarrel_%d" % fi, "tier": "0m", "shape": "cylinder", "radius": 0.42, "height": 0.90, "pos": fp + Vector3(0.0, 0.45, 0.0), "yaw": 0.0})
		audit_items.append({"id": "harbor_flower_%d" % fi, "category": "flower_barrel", "tier": "0m", "pos": fp, "size": Vector3(0.8, 0.9, 0.8), "yaw": 0.0, "sample_mode": "center", "allow_water": false})

	# Grounded waterfront benches
	var benches: Array[Array] = [
		[Vector3(-40.0, 0.25, 42.2), 180.0],
		[Vector3(-4.5, 0.25, 43.2), 180.0],
		[Vector3(12.0, 0.25, 43.2), 180.0],
		[Vector3(31.2, 0.25, 30.0), 180.0],
	]
	for bi in range(benches.size()):
		var b := benches[bi] as Array
		var bp := b[0] as Vector3
		var byaw := float(b[1])
		H.place_prop_glb(GLB_BENCH, "HarborBench_%d" % bi, bp, byaw, 1.0, _props_root, true)
		prop_collider_specs.append({"id": "HarborBench_%d" % bi, "tier": "0m", "shape": "box", "pos": bp + Vector3(0.0, 0.35, 0.0), "size": Vector3(1.6, 0.70, 0.70), "yaw": byaw})
		audit_items.append({"id": "harbor_bench_%d" % bi, "category": "bench", "tier": "0m", "pos": bp, "size": Vector3(1.6, 0.70, 0.70), "yaw": byaw, "sample_mode": "center", "allow_water": false})


func _build_harbor_sailboats() -> void:
	# Three detailed wooden voxel-style sailboats moored in open harbor bay (clear of 0m quays & plunge basin)
	var boats: Array[Array] = [
		["HarborSailboat_0", Vector3(-24.0, _water_y, 51.5), -24.0, 1.15, Color("#2C7D72")],
		["HarborSailboat_1", Vector3(-4.5, _water_y, 53.8), 14.0, 1.25, Color("#B83E30")],
		["HarborSailboat_2", Vector3(26.5, _water_y, 41.5), 32.0, 1.10, Color("#356CA2")],
	]
	for bi in range(boats.size()):
		var bd := boats[bi] as Array
		var bid := str(bd[0])
		var bpos := bd[1] as Vector3
		var byaw := float(bd[2])
		var bsc := float(bd[3])
		var trim_col := bd[4] as Color

		var boat_pivot := H.make_child(bid, _props_root)
		boat_pivot.position = bpos
		boat_pivot.rotation_degrees.y = byaw

		var st_rig := H.begin_st()
		H.current_box_offset = bpos
		H.current_box_basis = Basis(Vector3.UP, deg_to_rad(byaw))
		var col_hull := Color("#744829")
		var col_keel := Color("#4A2C17")
		var col_deck := Color("#A27549")
		var col_sail := Color("#F4E9D4")

		# Tapered hull sections along local Z (-Z = pointed bow, +Z = transom stern)
		H._add_box_local(st_rig, Vector3(1.55 * bsc, 0.45 * bsc, 4.6 * bsc), Vector3(0.0, -0.10 * bsc, 0.25 * bsc), 0.0, col_keel)
		H._add_box_local(st_rig, Vector3(2.25 * bsc, 0.48 * bsc, 4.9 * bsc), Vector3(0.0, 0.28 * bsc, 0.15 * bsc), 0.0, col_hull)
		H._add_box_local(st_rig, Vector3(2.42 * bsc, 0.20 * bsc, 5.1 * bsc), Vector3(0.0, 0.62 * bsc, 0.10 * bsc), 0.0, trim_col)
		# Pointed tapered bow wedge & angled bowsprit spar
		H._add_box_local(st_rig, Vector3(1.35 * bsc, 0.56 * bsc, 1.0 * bsc), Vector3(0.0, 0.34 * bsc, -2.82 * bsc), 0.0, col_hull)
		H._add_box_local(st_rig, Vector3(0.68 * bsc, 0.50 * bsc, 0.7 * bsc), Vector3(0.0, 0.42 * bsc, -3.68 * bsc), 0.0, col_keel)
		H._add_box_basis(st_rig, Vector3(0.14 * bsc, 0.14 * bsc, 2.2 * bsc), Vector3(0.0, 0.92 * bsc, -3.95 * bsc), Basis(Vector3.RIGHT, deg_to_rad(14.0)), col_keel)
		# Planked inner deck, side gunwales, stern cabin bench & deck cargo crates
		H._add_box_local(st_rig, Vector3(2.05 * bsc, 0.14 * bsc, 4.4 * bsc), Vector3(0.0, 0.52 * bsc, 0.15 * bsc), 0.0, col_deck)
		H._add_box_local(st_rig, Vector3(0.18 * bsc, 0.26 * bsc, 4.7 * bsc), Vector3(-1.08 * bsc, 0.86 * bsc, 0.05 * bsc), 0.0, col_keel)
		H._add_box_local(st_rig, Vector3(0.18 * bsc, 0.26 * bsc, 4.7 * bsc), Vector3(1.08 * bsc, 0.86 * bsc, 0.05 * bsc), 0.0, col_keel)
		H._add_box_local(st_rig, Vector3(2.38 * bsc, 0.34 * bsc, 0.22 * bsc), Vector3(0.0, 0.88 * bsc, 2.58 * bsc), 0.0, col_keel)
		H._add_box_local(st_rig, Vector3(1.55 * bsc, 0.44 * bsc, 0.90 * bsc), Vector3(0.0, 0.84 * bsc, 1.95 * bsc), 0.0, col_hull)
		H._add_box_local(st_rig, Vector3(0.62 * bsc, 0.52 * bsc, 0.62 * bsc), Vector3(-0.42 * bsc, 0.86 * bsc, 0.65 * bsc), 12.0, Color("#B48452"))
		H._add_box_local(st_rig, Vector3(0.50 * bsc, 0.44 * bsc, 0.50 * bsc), Vector3(0.40 * bsc, 0.82 * bsc, 0.80 * bsc), -18.0, Color("#8C5D32"))

		# Tall mast, upper yardarm, lower boom, cream canvas square sail & fore-triangle jib
		H._add_box_local(st_rig, Vector3(0.20 * bsc, 5.9 * bsc, 0.20 * bsc), Vector3(0.0, 3.35 * bsc, -0.25 * bsc), 0.0, col_keel)
		H._add_box_local(st_rig, Vector3(3.6 * bsc, 0.15 * bsc, 0.15 * bsc), Vector3(0.0, 5.25 * bsc, -0.10 * bsc), 0.0, col_keel)
		H._add_box_local(st_rig, Vector3(3.3 * bsc, 0.14 * bsc, 0.14 * bsc), Vector3(0.0, 2.05 * bsc, -0.10 * bsc), 0.0, col_keel)
		H._add_box_local(st_rig, Vector3(3.35 * bsc, 3.05 * bsc, 0.10 * bsc), Vector3(0.0, 3.65 * bsc, -0.02 * bsc), 0.0, col_sail)
		H._add_box_basis(st_rig, Vector3(0.09 * bsc, 2.8 * bsc, 1.45 * bsc), Vector3(0.0, 3.05 * bsc, -1.75 * bsc), Basis(Vector3.RIGHT, deg_to_rad(-24.0)), Color("#EFE2C8"))
		# Pennant flag at mast top
		H._add_box_local(st_rig, Vector3(0.08 * bsc, 0.34 * bsc, 1.05 * bsc), Vector3(0.0, 6.08 * bsc, 0.30 * bsc), 0.0, trim_col)
		H.current_box_offset = Vector3.ZERO
		H.current_box_basis = Basis.IDENTITY

		H.commit_st(st_rig, "%s_ShipMesh" % bid, boat_pivot, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
		asset_load_status[bid] = true

		sailboat_pivots.append(boat_pivot)
		prop_collider_specs.append({"id": bid, "tier": "0m", "shape": "box", "pos": bpos + Vector3(0.0, 1.2, 0.0), "size": Vector3(2.8 * bsc, 2.8, 6.8 * bsc), "yaw": byaw})
		audit_items.append({"id": bid, "category": "sailboat", "tier": "0m", "pos": bpos, "size": Vector3(2.8 * bsc, 2.0, 6.5 * bsc), "yaw": byaw, "sample_mode": "center", "allow_water": true})


func _build_harbor_shore_trees_and_lamps() -> void:
	var pines: Array[Array] = [
		[Vector3(-63.5, 1.9, 16.5), 18.0, 1.25],
		[Vector3(44.0, 2.3, 24.5), -26.0, 1.20],
		[Vector3(42.5, 3.2, 12.0), 34.0, 1.30],
	]
	for pi in range(pines.size()):
		var pd := pines[pi] as Array
		var pp := pd[0] as Vector3
		var q := _sup.query_top_y(pp.x, pp.z, pp.y + 1.5, false)
		var gy := float(q["y"]) if bool(q["hit"]) else pp.y
		var gp := Vector3(pp.x, gy, pp.z)
		H.place_prop_glb(GLB_PINE_TREE, "HarborShorePine_%d" % pi, gp, float(pd[1]), float(pd[2]), _props_root, true, 0.08)
		audit_items.append({"id": "harbor_pine_%d" % pi, "category": "tree", "tier": "0m", "pos": gp, "size": Vector3(1.0, 4.5, 1.0), "yaw": 0.0, "sample_mode": "center", "allow_water": false})

	var lamps: Array[Array] = [
		[Vector3(-56.2, 0.25, 36.5), true],
		[Vector3(-42.5, 0.25, 38.0), false],
		[Vector3(-30.5, 0.25, 32.0), true],
		[Vector3(-12.0, 0.25, 32.0), false],
		[Vector3(-1.5, 0.25, 39.5), true],
		[Vector3(12.5, 0.25, 39.8), false],
		[Vector3(24.0, 0.25, 29.8), true],
		[Vector3(35.4, 0.25, 21.5), false],
		[Vector3(35.4, 0.25, 15.6), true],
	]
	for li in range(lamps.size()):
		var ld := lamps[li] as Array
		H.add_wooden_pole_lantern(_st_wood, _st_flame_outer, _st_flame_core, _lamps_root, ld[0] as Vector3, "0m", "HarborLamp_%d" % li, bool(ld[1]), prop_collider_specs, audit_items)
