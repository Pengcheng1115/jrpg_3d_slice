extends Node3D
class_name C3CollisionBuilder

## Round 20 Stage 3 Unified Full-City Collision & Edge Guardrail Builder (3.2)
## Layers:
##   1 (1):  Walkable floors, bridges, boardwalks, stair treads, terraces
##   2 (2):  Solid structures (buildings, cliff cores, trees, props, lamps, carts, boats)
##   3 (4):  NPCs (handled by C3TownInteractionManager + ambient villagers)
##   6 (32): Edge guardrails & railings (prevents falling off any tier/stair/bridge/quay)

const LAYER_WALKABLE := 1
const LAYER_SOLID := 2
const LAYER_NPC := 4
const LAYER_GUARDRAIL := 32

const PlazaBuilderScript := preload("res://scripts/round20_stage3/c3_plaza_and_horizon_builder.gd")

var walkable_body: StaticBody3D = null
var solid_body: StaticBody3D = null
var guardrail_body: StaticBody3D = null
var villager_body: StaticBody3D = null

var registered_solid_entities: Array[Dictionary] = []
var collision_stats: Dictionary = {}


func build_all_collisions(
	town_root: Node3D,
	plaza_builder: Node3D,
	mid_cliff_builder: Node3D,
	harbor_builder: Node3D,
	summit_builder: Node3D
) -> Dictionary:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()

	registered_solid_entities.clear()
	collision_stats.clear()

	walkable_body = StaticBody3D.new()
	walkable_body.name = "WalkableFloorsBody"
	walkable_body.collision_layer = LAYER_WALKABLE
	walkable_body.collision_mask = 0
	walkable_body.set_meta("walkable_surface", true)
	add_child(walkable_body)

	solid_body = StaticBody3D.new()
	solid_body.name = "SolidStructuresBody"
	solid_body.collision_layer = LAYER_SOLID
	solid_body.collision_mask = 0
	solid_body.set_meta("solid_obstacle", true)
	add_child(solid_body)

	guardrail_body = StaticBody3D.new()
	guardrail_body.name = "EdgeGuardrailsBody"
	guardrail_body.collision_layer = LAYER_GUARDRAIL
	guardrail_body.collision_mask = 0
	guardrail_body.set_meta("edge_guardrail", true)
	add_child(guardrail_body)

	villager_body = StaticBody3D.new()
	villager_body.name = "AmbientVillagersColliderBody"
	villager_body.collision_layer = LAYER_NPC
	villager_body.collision_mask = 0
	add_child(villager_body)

	_build_0m_harbor_floor_and_guardrails()
	_build_12m_mid_cliff_floor_and_guardrails()
	_build_24m_plaza_floor_and_guardrails()
	_build_summit_links_from_builder(summit_builder)
	_build_cliff_wall_cam_colliders()

	_register_prop_specs_from_builder(plaza_builder)
	_register_prop_specs_from_builder(mid_cliff_builder)
	_register_prop_specs_from_builder(harbor_builder)
	_register_summit_solids(summit_builder)
	_build_glb_building_and_prop_colliders(town_root)

	collision_stats = {
		"walkable_shapes": walkable_body.get_child_count(),
		"solid_shapes": solid_body.get_child_count(),
		"guardrail_shapes": guardrail_body.get_child_count(),
		"ambient_npc_shapes": villager_body.get_child_count(),
		"registered_entities": registered_solid_entities.size(),
	}
	return collision_stats


# ---------------------------------------------------------------------------
# 1. 0m Harbor Walkable Floors & Complete Perimeter Guardrails
# ---------------------------------------------------------------------------
func _build_0m_harbor_floor_and_guardrails() -> void:
	# West Quay main + mill terrace (Y_top = +0.25m, extended East to -23.80 under Arch0mSeg_0!)
	_add_walk_box("WestQuayMain", Vector3(15.2, 1.5, 12.0), Vector3(-31.4, -0.50, 18.8), 0.0)
	_add_walk_box("WestQuayMill", Vector3(12.2, 1.5, 6.8), Vector3(-32.9, -0.50, 9.8), 0.0)
	_add_walk_box("Arch0mWestApron", Vector3(1.8, 0.65, 3.6), Vector3(-24.1, -0.075, 16.5), 0.0)
	_add_walk_box("Arch0mEastApron", Vector3(1.8, 0.65, 3.6), Vector3(-12.3, -0.075, 16.5), 0.0)

	# Single-Arch Stone Footbridge (X = -24.2..-12.2, Z = 16.5, width 3.4m, 13 curved arch segments)
	var p0 := Vector3(-24.2, 0.25, 16.5)
	var p1 := Vector3(-12.2, 0.25, 16.5)
	var width_m := 3.4
	var segs := 13
	for si in range(segs):
		var t := (float(si) + 0.5) / float(segs)
		var ang := t * PI
		var ax := lerpf(p0.x, p1.x, t)
		var ay := 0.28 + sin(ang) * 1.48
		var seg_l := (p1.x - p0.x) / float(segs) + 0.14
		var pitch := rad_to_deg(atan2(cos(ang) * 1.48 * PI, p1.x - p0.x))
		var sb := Basis(Vector3.FORWARD, deg_to_rad(-pitch))
		_add_walk_basis("Arch0mSeg_%d" % si, Vector3(seg_l, 0.52, width_m), Vector3(ax, ay, p0.z), sb)
		for sz_v in [-1.0, 1.0]:
			var sz := float(sz_v) * (width_m * 0.5 - 0.10)
			_add_guard_basis("Arch0mRail_%d_%s" % [si, "S" if sz_v > 0 else "N"], Vector3(seg_l + 0.05, 2.2, 0.26), Vector3(ax, ay + 1.0, p0.z + sz), sb)

	# East Quay Stone Platform (X = -12.5..+13.0, Z = 10.0..23.6, Y_top = +0.25m)
	_add_walk_box("EastQuayMain", Vector3(25.5, 1.5, 13.6), Vector3(0.25, -0.50, 16.8), 0.0)

	# West Quay perimeter guardrails (leave Arch_0m entry at X=-24.4, Z=14.8..18.2 open)
	_add_guard_box("WQ_RailN", Vector3(12.6, 2.4, 0.30), Vector3(-32.9, 1.2, 6.4), 0.0)
	_add_guard_box("WQ_RailW", Vector3(0.30, 2.4, 18.6), Vector3(-39.0, 1.2, 15.6), 0.0)
	_add_guard_box("WQ_RailS", Vector3(14.8, 2.4, 0.30), Vector3(-31.7, 1.2, 24.8), 0.0)
	_add_guard_box("WQ_RailENorth", Vector3(0.30, 2.4, 7.0), Vector3(-26.8, 1.2, 9.9), 0.0)
	_add_guard_box("WQ_RailCornerStep", Vector3(2.6, 2.4, 0.30), Vector3(-25.6, 1.2, 13.2), 0.0)
	_add_guard_box("WQ_RailEMid", Vector3(0.32, 2.4, 2.2), Vector3(-24.4, 1.2, 14.0), 0.0)
	_add_guard_box("WQ_RailESouth", Vector3(0.32, 2.4, 7.2), Vector3(-24.4, 1.2, 21.5), 0.0)

	# East Quay perimeter guardrails (open ONLY at Arch_0m Z=14.8..18.2, Stair X=-11.5..-9.3 at Z=10.0, Causeway Z=12.8..15.6 at X=12.9)
	_add_guard_box("EQ_RailS", Vector3(25.8, 2.4, 0.32), Vector3(0.25, 1.2, 23.6), 0.0)
	_add_guard_box("EQ_RailWNorth", Vector3(0.30, 2.4, 5.0), Vector3(-12.5, 1.2, 12.4), 0.0)
	_add_guard_box("EQ_RailWSouth", Vector3(0.30, 2.4, 5.6), Vector3(-12.5, 1.2, 20.9), 0.0)
	_add_guard_box("EQ_RailN_West", Vector3(1.2, 2.4, 0.30), Vector3(-12.0, 1.2, 10.0), 0.0)
	_add_guard_box("EQ_RailN_East", Vector3(22.4, 2.4, 0.30), Vector3(1.9, 1.2, 10.0), 0.0)
	_add_guard_box("EQ_RailENorth", Vector3(0.30, 2.4, 3.0), Vector3(12.9, 1.2, 11.4), 0.0)
	_add_guard_box("EQ_RailESouth", Vector3(0.30, 2.4, 8.2), Vector3(12.9, 1.2, 19.6), 0.0)

	# 0m Elevator Docking Deck Perimeter (open North-West into Causeway and North into Elevator Shaft Gate)
	_add_guard_box("Elev0mDock_E", Vector3(0.30, 2.4, 3.0), Vector3(25.0, 1.2, 12.25), 0.0)
	_add_guard_box("Elev0mDock_S", Vector3(4.2, 2.4, 0.30), Vector3(23.0, 1.2, 13.75), 0.0)


# ---------------------------------------------------------------------------
# 2. +12m Mid-Cliff City Walkways, 7-Arch Bridge, Gatehouse & Guardrails
# ---------------------------------------------------------------------------
func _build_12m_mid_cliff_floor_and_guardrails() -> void:
	# Main +12.5m boardwalk polyline (exact match to c3_mid_cliff_builder.gd)
	var main_walk: Array[Vector3] = [
		Vector3(-12.2, 12.2, -7.8),
		Vector3(-11.4, 12.4, -1.0),
		Vector3(-11.0, 12.5, 5.4),
		Vector3(-8.2,  12.5, 11.4),
		Vector3(0.0,   12.5, 11.6),
		Vector3(9.5,   12.5, 11.4),
		Vector3(15.2,  12.6, 11.8),
		Vector3(22.4,  12.6, 11.2),
		Vector3(21.4,  12.6, 18.0),
		Vector3(21.4,  12.6, 28.5),
	]
	var w := 3.8
	for si in range(main_walk.size() - 1):
		var a := main_walk[si]
		var b := main_walk[si + 1]
		var span := b - a
		var h_len := Vector2(span.x, span.z).length()
		var yaw := rad_to_deg(atan2(-span.z, span.x))
		var pitch := rad_to_deg(atan2(span.y, maxf(0.01, h_len)))
		var b_yaw := Basis(Vector3.UP, deg_to_rad(yaw))
		var b_slope := b_yaw * Basis(Vector3.FORWARD, deg_to_rad(-pitch))
		var mid := (a + b) * 0.5
		_add_walk_basis("MainWalk_%d" % si, Vector3(span.length() + 0.55, 0.28, w), mid - Vector3(0.0, 0.14, 0.0), b_slope)

		# Outer (+side) railing on ALL segments, except right where South 0->12 stair joins (-8.7..-6.5) or Elevator (-1.4..+1.4 at seg 7/8)
		if si == 1:
			_add_walk_box("MainWalk_1_2_Elbow", Vector3(2.8, 0.28, 2.2), Vector3(-12.0, 12.36, 5.65), 0.0)
			_add_guard_basis("WalkRailOut_%d" % si, Vector3(span.length() + 0.4, 2.4, 0.28), mid + b_yaw * Vector3(0.0, 1.1, w * 0.5 + 0.06), b_slope)
			_add_guard_basis("WalkRailIn_%d" % si, Vector3(span.length() + 0.4, 2.4, 0.28), mid + b_yaw * Vector3(0.0, 1.1, -(w * 0.5 + 0.06)), b_slope)
			_add_guard_box("WalkRail1_2_Corner", Vector3(0.30, 2.4, 1.65), Vector3(-12.88, 13.6, 5.82), 14.0)
		elif si == 2:
			# Segment (-11.0, 5.4) -> (-8.2, 11.4): Seal outside-elbow triangular floor pocket + inner rail trimmed clear of MainWalk_3!
			_add_walk_box("MainWalk_2_3_Elbow", Vector3(3.0, 0.28, 2.8), Vector3(-8.8, 12.36, 12.4), 0.0)
			_add_guard_basis("WalkRailOut_%d" % si, Vector3(span.length() + 0.4, 2.4, 0.28), mid + b_yaw * Vector3(0.0, 1.1, w * 0.5 + 0.06), b_slope)
			var rail2_in_a := Vector2(-9.22, 4.57)
			var rail2_in_b := Vector2(-6.85, 9.65)
			var r2_span := rail2_in_b - rail2_in_a
			var r2_mid := (rail2_in_a + rail2_in_b) * 0.5
			var r2_yaw := rad_to_deg(atan2(-r2_span.y, r2_span.x))
			_add_guard_box("WalkRailIn_%d" % si, Vector3(r2_span.length() + 0.15, 2.4, 0.28), Vector3(r2_mid.x, 13.6, r2_mid.y), r2_yaw)
			# Seal outer SW elbow corner between (-9.98, 12.23) and (-8.2, 13.45)
			_add_guard_box("WalkRail2_3_Corner", Vector3(2.3, 2.4, 0.28), Vector3(-9.1, 13.6, 12.84), -34.0)
		elif si == 3:
			# Segment (-8.2, 11.4) -> (0.0, 11.6): Outer south solid across full span; Inner north connects (-6.85, 9.65) -> Stair_6m_12m (-6.8..-4.8) -> RailMid (-4.8..-3.5) -> SouthApproach (-3.5..-0.9) -> RailE (-0.9..0.0)
			_add_guard_box("WalkRail3Out_Full", Vector3(8.6, 2.4, 0.28), Vector3(-4.1, 13.6, 13.45), 0.0)
			_add_guard_box("WalkRail3In_Mid", Vector3(1.3, 2.4, 0.28), Vector3(-4.15, 13.6, 9.65), 0.0)
			_add_guard_box("WalkRail3In_E", Vector3(1.1, 2.4, 0.28), Vector3(-0.45, 13.6, 9.65), 0.0)
		elif si == 6:
			# Segment (15.2, 11.8) -> (22.4, 11.2): trim South rail at MainWalk_7 junction & leave Elevator north-east entrance open
			_add_walk_box("MainWalk_6_7_Corner", Vector3(2.8, 0.28, 3.2), Vector3(20.6, 12.46, 13.2), 0.0)
			_add_walk_box("MainWalk_7_ElevApron", Vector3(2.6, 0.28, 2.2), Vector3(23.3, 12.46, 12.35), 0.0)
			var r6_a := Vector2(15.05, 13.75)
			var r6_b := Vector2(20.20, 13.32)
			var r6_span := r6_b - r6_a
			var r6_mid := (r6_a + r6_b) * 0.5
			var r6_yaw := rad_to_deg(atan2(-r6_span.y, r6_span.x))
			_add_guard_box("WalkRail6Out_W", Vector3(r6_span.length() + 0.2, 2.4, 0.28), Vector3(r6_mid.x, 13.7, r6_mid.y), r6_yaw)
			_add_guard_box("WalkRail6In_W", Vector3(3.6, 2.4, 0.28), Vector3(17.0, 13.7, 9.7), 0.0)
		elif si == 7:
			# Segment (22.4, 11.2) -> (21.4, 18.0): trace exact tapered W/E boardwalk edges to Elev12mDock_E & WalkRail8
			var r7e_a := Vector2(24.35, 11.15)
			var r7e_b := Vector2(23.30, 18.25)
			var r7e_span := r7e_b - r7e_a
			var r7e_mid := (r7e_a + r7e_b) * 0.5
			var r7e_yaw := rad_to_deg(atan2(-r7e_span.y, r7e_span.x))
			_add_guard_box("WalkRail7_E", Vector3(r7e_span.length() + 0.25, 2.4, 0.28), Vector3(r7e_mid.x, 13.7, r7e_mid.y), r7e_yaw)
			var r7w_a := Vector2(20.15, 13.28)
			var r7w_b := Vector2(19.50, 18.20)
			var r7w_span := r7w_b - r7w_a
			var r7w_mid := (r7w_a + r7w_b) * 0.5
			var r7w_yaw := rad_to_deg(atan2(-r7w_span.y, r7w_span.x))
			_add_guard_box("WalkRail7_W", Vector3(r7w_span.length() + 0.25, 2.4, 0.28), Vector3(r7w_mid.x, 13.7, r7w_mid.y), r7w_yaw)
		elif si == 8:
			# Dead-end South Promontory (21.4, 18.0) -> (21.4, 28.5): close both sides AND South end!
			_add_guard_box("WalkRail8_E", Vector3(0.28, 2.4, 10.8), Vector3(23.3, 13.7, 23.3), 0.0)
			_add_guard_box("WalkRail8_W", Vector3(0.28, 2.4, 10.8), Vector3(19.5, 13.7, 23.3), 0.0)
			_add_guard_box("WalkRail8_EndS", Vector3(4.2, 2.4, 0.28), Vector3(21.4, 13.7, 28.6), 0.0)
		elif si == 0:
			# Segment (-12.2, -7.8) -> (-11.4, -1.0): West edge starts South of Bridge7ArchDeck join (-13.85, -5.46)
			_add_guard_box("WalkRailOut_0", Vector3(4.8, 2.4, 0.28), Vector3(-13.60, 13.4, -3.13), yaw)
			_add_guard_basis("WalkRailIn_0", Vector3(span.length() + 0.4, 2.4, 0.28), mid + b_yaw * Vector3(0.0, 1.1, -(w * 0.5 + 0.06)), b_slope)
		else:
			_add_guard_basis("WalkRailOut_%d" % si, Vector3(span.length() + 0.4, 2.4, 0.28), mid + b_yaw * Vector3(0.0, 1.1, w * 0.5 + 0.06), b_slope)
			_add_guard_basis("WalkRailIn_%d" % si, Vector3(span.length() + 0.4, 2.4, 0.28), mid + b_yaw * Vector3(0.0, 1.1, -(w * 0.5 + 0.06)), b_slope)

	# 12m Elevator Docking Deck Guardrails (seal Z=8.65..9.7 West step, North cliff, East & South shaft perimeter; West shaft opens via _shaft_gate_12m)
	_add_guard_box("Elev12mDock_N", Vector3(7.0, 2.4, 0.28), Vector3(21.1, 13.6, 8.65), 0.0)
	_add_guard_box("Elev12mDock_W", Vector3(0.28, 2.4, 1.35), Vector3(17.80, 13.6, 9.20), 0.0)
	_add_guard_box("Elev12mDock_E", Vector3(0.28, 2.4, 2.9), Vector3(24.55, 13.7, 10.0), 0.0)
	_add_guard_box("Elev12mDock_S", Vector3(3.25, 2.4, 0.28), Vector3(23.10, 13.7, 11.38), 0.0)

	# 7-Arch Entrance Bridge + West Bridgehead + Gatehouse Courtyard
	var b_start := Vector3(-46.0, 11.6, 12.0)
	var b_end := Vector3(-12.6, 12.2, -9.6)
	var b_span := b_end - b_start
	var b_len := Vector2(b_span.x, b_span.z).length()
	var b_yaw := rad_to_deg(atan2(-b_span.z, b_span.x))
	var b_pitch := rad_to_deg(atan2(b_span.y, maxf(0.01, b_len)))
	var gb := Basis(Vector3.UP, deg_to_rad(b_yaw))
	var b_slope := gb * Basis(Vector3.FORWARD, deg_to_rad(-b_pitch))
	var b_mid := (b_start + b_end) * 0.5
	var deck_w := 6.0

	_add_walk_basis("Bridge7ArchDeck", Vector3(b_span.length() + 2.0, 0.50, deck_w), b_mid - Vector3(0.0, 0.25, 0.0), b_slope)
	# Bridge left & right stone parapet guardrails (Rail_R terminates cleanly at WalkRailOut_0 (-13.85, -5.46))
	_add_guard_basis("Bridge7ArchRail_L", Vector3(b_span.length() - 0.2, 2.4, 0.45), b_mid + gb * Vector3(-0.3, 1.1, -deck_w * 0.5 + 0.12), b_slope)
	_add_guard_basis("Bridge7ArchRail_R", Vector3(b_span.length() - 3.1, 2.4, 0.45), b_mid + gb * Vector3(-1.85, 1.1, deck_w * 0.5 - 0.12), b_slope)

	# West Bridgehead approach pad + 3-sided end boundary
	var wh_center := b_start + gb * Vector3(-6.8, -0.20, 0.0)
	_add_walk_box("WestBridgeheadPad", Vector3(14.0, 0.40, deck_w + 1.4), wh_center, b_yaw)
	_add_guard_box("WestBridgeheadRail_L", Vector3(14.2, 2.4, 0.40), b_start + gb * Vector3(-6.8, 1.1, -(deck_w * 0.5 + 0.45)), b_yaw)
	_add_guard_box("WestBridgeheadRail_R", Vector3(14.2, 2.4, 0.40), b_start + gb * Vector3(-6.8, 1.1, deck_w * 0.5 + 0.45), b_yaw)
	_add_guard_box("WestBridgeheadEndWall", Vector3(0.50, 2.8, deck_w + 1.8), b_start + gb * Vector3(-13.6, 1.3, 0.0), b_yaw)

	# Gatehouse courtyard pass-through floor (open North into North Stair and South into MainWalk_0)
	_add_walk_box("GatehouseCourtyardFloor", Vector3(8.8, 0.40, 10.0), b_end + gb * Vector3(2.4, -0.15, 0.0), b_yaw)
	_add_guard_box("GatehouseCourt_W_N", Vector3(0.32, 2.4, 3.0), b_end + gb * Vector3(-0.2, 1.1, -4.1), b_yaw)
	_add_guard_box("GatehouseCourt_N_Rim", Vector3(2.4, 2.4, 0.32), b_end + gb * Vector3(0.8, 1.1, -5.0), b_yaw)
	_add_guard_box("GatehouseCourt_EastBack", Vector3(0.40, 2.6, 8.8), Vector3(-9.6, 13.4, -9.6), 0.0)
	_add_guard_box("GatehouseCourt_SE_Wing", Vector3(0.80, 2.6, 0.40), Vector3(-9.9, 13.4, -5.4), 0.0)


# ---------------------------------------------------------------------------
# 3. +24m Main Plaza Floor, Balustrades, SE Skybridge Apron & Cliff Guardrails
# ---------------------------------------------------------------------------
func _build_24m_plaza_floor_and_guardrails() -> void:
	# Exact polygon matching PlazaCobbleDeckMesh in c3_plaza_and_horizon_builder.gd
	var west_poly: Array[Vector2] = [
		Vector2(-11.8, 7.6),
		Vector2(-11.8, 4.4),
		Vector2(-11.0, 3.2),
		Vector2(-9.5, -2.6),
		Vector2(-7.4, -8.2),
		Vector2(-6.2, -13.8),
		Vector2(-5.4, -18.5),
	]
	var east_x := 18.0
	for i in range(west_poly.size() - 1):
		var a := west_poly[i]
		var b := west_poly[i + 1]
		var left_x := minf(a.x, b.x)
		var z0 := minf(a.y, b.y)
		var z1 := maxf(a.y, b.y)
		var w := east_x - left_x
		var d := z1 - z0
		_add_walk_box("PlazaFloorSeg_%d" % i, Vector3(w, 0.28, d + 0.25), Vector3((left_x + east_x) * 0.5, 23.86, (z0 + z1) * 0.5), 0.0)

	# SE Plaza Elevator Apron bridging Z=7.6 -> Z=9.4 Skybridge + 24m Skybridge itself
	_add_walk_box("PlazaSE_ElevApron", Vector3(3.8, 0.36, 3.8), Vector3(16.1, 23.82, 9.1), 0.0)
	_add_walk_box("PlazaSkybridge24m", Vector3(5.6, 0.35, 2.8), Vector3(19.0, 23.85, 9.4), 0.0)
	_add_guard_box("PlazaSE_ApronRailW", Vector3(0.28, 2.4, 3.8), Vector3(14.3, 25.1, 9.3), 0.0)
	_add_guard_box("PlazaSE_ApronRailS", Vector3(4.0, 2.4, 0.28), Vector3(16.2, 25.1, 10.9), 0.0)
	_add_guard_box("Skybridge24mRailS", Vector3(5.6, 2.4, 0.26), Vector3(19.0, 25.1, 10.8), 0.0)
	_add_guard_box("Skybridge24mRailN", Vector3(5.6, 2.4, 0.26), Vector3(19.0, 25.1, 8.0), 0.0)

	# West Balustrade continuous guardrails (strictly flush with bal_pts!)
	var bal_pts: Array[Vector2] = [
		Vector2(-11.8, 7.6),
		Vector2(-11.4, 4.4),
		Vector2(-10.6, 3.2),
		Vector2(-9.5, -2.6),
		Vector2(-7.4, -8.2),
		Vector2(-6.2, -13.6),
	]
	for si in range(bal_pts.size() - 1):
		var a := bal_pts[si]
		var b := bal_pts[si + 1]
		var seg := b - a
		var yaw := rad_to_deg(atan2(-seg.y, seg.x))
		var mid := (a + b) * 0.5
		_add_guard_box("PlazaWestBal_%d" % si, Vector3(seg.length() + 0.4, 2.4, 0.45), Vector3(mid.x, 25.1, mid.y), yaw)

	# South Parapet guardrails (gap -9.4..-6.2 for South Stair & 14.4..17.8 for SE Elevator Skybridge!)
	_add_guard_box("PlazaSouthBal_W", Vector3(2.5, 2.4, 0.44), Vector3(-10.6, 25.1, 7.55), 0.0)
	_add_guard_box("PlazaSouthBal_Main", Vector3(20.6, 2.4, 0.44), Vector3(4.1, 25.1, 7.55), 0.0)

	# NW Plaza Rim behind b_house_01 (leave Z=-16.0..-13.6 OPEN for NW Stair bridge!)
	_add_guard_box("PlazaNW_RimClose", Vector3(0.40, 2.4, 2.6), Vector3(-5.6, 25.1, -17.3), 0.0)
	# North Plaza Rim (X=-5.4..+8.4 main rim + X=8.5..18.0 low ceiling-safe rim under +26.1m Chapel terrace & Stair_26m_30m)
	_add_guard_box("PlazaNorth_RimW", Vector3(14.0, 2.4, 0.40), Vector3(1.5, 25.1, -18.5), 0.0)
	_add_guard_box("PlazaNorth_RimE_Low", Vector3(9.6, 2.25, 0.40), Vector3(13.25, 25.05, -18.5), 0.0)
	_add_guard_box("PlazaEast_Rim", Vector3(0.40, 2.4, 26.2), Vector3(17.9, 25.1, -5.4), 0.0)
	_add_guard_box("PlazaChapelSide_E", Vector3(0.40, 2.4, 6.2), Vector3(17.8, 26.2, -16.0), 0.0)
	_add_guard_box("PlazaChapelFore_W", Vector3(0.40, 2.4, 3.2), Vector3(9.0, 27.0, -16.4), 0.0)


# ---------------------------------------------------------------------------
# 4. Summit & Unified Stairs from SummitBuilder
# ---------------------------------------------------------------------------
func _build_summit_links_from_builder(summit_builder: Node3D) -> void:
	if summit_builder == null:
		return
	var walks: Variant = summit_builder.get("walkable_box_specs")
	if walks is Array:
		for ws_v in (walks as Array):
			var ws := ws_v as Dictionary
			if ws.has("basis"):
				_add_walk_basis(str(ws.get("id", "SWalk")), ws["size"] as Vector3, ws["pos"] as Vector3, ws["basis"] as Basis)
			else:
				_add_walk_box(str(ws.get("id", "SWalk")), ws["size"] as Vector3, ws["pos"] as Vector3, float(ws.get("yaw", 0.0)))

	var rails: Variant = summit_builder.get("guardrail_box_specs")
	if rails is Array:
		for gs_v in (rails as Array):
			var gs := gs_v as Dictionary
			if gs.has("basis"):
				_add_guard_basis(str(gs.get("id", "SRail")), gs["size"] as Vector3, gs["pos"] as Vector3, gs["basis"] as Basis)
			else:
				_add_guard_box(str(gs.get("id", "SRail")), gs["size"] as Vector3, gs["pos"] as Vector3, float(gs.get("yaw", 0.0)))


# ---------------------------------------------------------------------------
# 5. Cliff Mountain Cores (for camera SpringArm3D collision & non-fall backing)
# ---------------------------------------------------------------------------
func _build_cliff_wall_cam_colliders() -> void:
	# Central cliff wall core behind +12m boardwalk & under +24m Plaza (keeps X < -8.7 and Z >= 2.5 clear for MainWalk_0/1 & Stair_6m_12m)
	_add_solid_box("CliffCore_Central", "0m", Vector3(22.4, 23.0, 11.0), Vector3(2.5, 11.4, -3.0), 0.0, false)
	_add_solid_box("CliffCore_East", "+12m", Vector3(13.0, 24.0, 22.0), Vector3(29.0, 11.8, -3.5), 0.0, false)
	_add_solid_box("CliffCore_Summit", "+24m", Vector3(21.0, 23.0, 18.0), Vector3(5.9, 11.5, -26.5), 0.0, false)
	_add_solid_box("CliffCore_WestWall", "0m", Vector3(6.0, 12.0, 20.0), Vector3(-42.5, 5.5, 15.0), 0.0, false)


# ---------------------------------------------------------------------------
# 6. Prop Specs & Auto-Fitted GLB Entity Colliders
# ---------------------------------------------------------------------------
func _register_prop_specs_from_builder(builder: Node3D) -> void:
	if builder == null:
		return
	var specs: Variant = builder.get("prop_collider_specs")
	if not (specs is Array):
		return
	for sp_v in (specs as Array):
		if not (sp_v is Dictionary):
			continue
		var sp := sp_v as Dictionary
		var sid := str(sp.get("id", "Prop"))
		var tier := str(sp.get("tier", "+24m"))
		var shape_kind := str(sp.get("shape", "box"))
		var pos := sp.get("pos", Vector3.ZERO) as Vector3
		var yaw := float(sp.get("yaw", 0.0))
		var occ_meshes: Array = sp.get("occluder_meshes", []) as Array
		if shape_kind == "cylinder":
			var rad := float(sp.get("radius", 0.5))
			var ht := float(sp.get("height", 1.5))
			var cs := _add_solid_cylinder(sid, tier, rad, ht, pos, true)
			if cs != null and not occ_meshes.is_empty():
				cs.set_meta("occluder_meshes", occ_meshes)
		else:
			var sz := sp.get("size", Vector3.ONE) as Vector3
			var cs := _add_solid_box(sid, tier, sz, pos, yaw, true)
			if cs != null and not occ_meshes.is_empty():
				cs.set_meta("occluder_meshes", occ_meshes)


func _register_summit_solids(summit_builder: Node3D) -> void:
	if summit_builder == null:
		return
	var specs: Variant = summit_builder.get("solid_box_specs")
	if not (specs is Array):
		return
	for sp_v in (specs as Array):
		if not (sp_v is Dictionary):
			continue
		var sp := sp_v as Dictionary
		_add_solid_box(
			str(sp.get("id", "SummitSolid")),
			str(sp.get("tier", "+34m")),
			sp.get("size", Vector3.ONE) as Vector3,
			sp.get("pos", Vector3.ZERO) as Vector3,
			float(sp.get("yaw", 0.0)),
			bool(sp.get("register_entity", true))
		)


func _build_glb_building_and_prop_colliders(town_root: Node3D) -> void:
	if town_root == null:
		return

	# Giant Windmill Tower cylinder collider at WINDMILL_BASE (3.8, 26.8, -27.5)
	_add_solid_cylinder("GiantWindmillTower", "+24m", 3.45, 16.8, Vector3(3.8, 33.4, -27.5), true)

	# Walk scene tree once BEFORE MultiMesh batching frees tree/barrel GLB meshes
	var stack: Array[Node] = [town_root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		var nm := str(cur.name)

		if cur is Node3D:
			var n3 := cur as Node3D

			# 1. Buildings (Route B Houses, Warehouses, Mills, Chapel, Gatehouse)
			if nm.begins_with("PlazaHouse_") or nm == "EastHillCottage" or nm == "CliffsideWindbellChapel" or nm.begins_with("MidCliffHouse_") or nm in ["WestHarborRouteBMillHouse", "WestQuayCompanionHouse", "EastQuayWarehouseA", "EastQuayWarehouseB", "EastQuayCornerShop"]:
				var tier := _infer_tier(n3.global_position.y)
				var aabb := PlazaBuilderScript.compute_node_aabb(n3)
				if aabb.size.y > 0.5:
					var gscale := Vector3(n3.global_transform.basis.x.length(), n3.global_transform.basis.y.length(), n3.global_transform.basis.z.length())
					var w_sz := Vector3(maxf(0.8, aabb.size.x * gscale.x - 0.16), aabb.size.y * gscale.y + 0.6, maxf(0.8, aabb.size.z * gscale.z - 0.16))
					var w_center := n3.global_transform * aabb.get_center()
					var cs := _add_solid_box(nm, tier, w_sz, w_center, n3.global_rotation_degrees.y, true)
					if cs != null:
						var meshes := _collect_meshes_in(n3)
						if not meshes.is_empty():
							cs.set_meta("occluder_meshes", meshes)
				continue

			# 2. Gatehouse Arch Tunnel (2 Side Towers + Overhead Lintel, open central archway!)
			if nm == "Stage3RouteBGatehouse":
				var b_start := Vector3(-46.0, 11.6, 12.0)
				var b_end := Vector3(-12.6, 12.2, -9.6)
				var b_span := b_end - b_start
				var b_yaw := rad_to_deg(atan2(-b_span.z, b_span.x))
				var gb := Basis(Vector3.UP, deg_to_rad(b_yaw))
				_add_solid_box("GatehouseTowerL", "+12m", Vector3(3.4, 7.6, 2.2), b_end + gb * Vector3(-0.6, 3.8, -3.1), b_yaw, true)
				_add_solid_box("GatehouseTowerR", "+12m", Vector3(2.4, 7.6, 1.8), b_end + gb * Vector3(-0.4, 3.8, 3.5), b_yaw, true)
				_add_solid_box("GatehouseArchLintel", "+12m", Vector3(3.4, 4.2, 4.8), b_end + gb * Vector3(-0.4, 5.8, 0.0), b_yaw, false)
				continue

			# 3. Trees (Oak & Pine trunks, extended downward so raised planters sit solidly on the walkable floor)
			if nm.begins_with("PlazaOak") or nm.begins_with("WestQuayPine") or nm.begins_with("CliffEdgePine") or nm.begins_with("CrownPine") or nm.begins_with("EastCliffPine") or nm.begins_with("CliffPine"):
				var tier := _infer_tier(n3.global_position.y)
				var sc_y := n3.global_transform.basis.y.length()
				_add_solid_cylinder(nm, tier, 0.42 * sc_y, 5.2 * sc_y, n3.global_position + Vector3(0.0, 1.0 * sc_y, 0.0), true)
				continue

			# 4. Flower Barrels, Benches, Tables
			if nm.begins_with("PlazaFlowerBarrel") or nm.begins_with("ChapelStepBarrel") or nm.begins_with("WalkFlower") or nm.begins_with("WestQuayFlowers") or nm.begins_with("EastQuayFlowers"):
				var tier := _infer_tier(n3.global_position.y)
				var sc_y := n3.global_transform.basis.y.length()
				_add_solid_cylinder(nm, tier, 0.42 * sc_y, 0.90 * sc_y, n3.global_position + Vector3(0.0, 0.45 * sc_y, 0.0), true)
				continue

			if nm == "PlazaBenchNorth" or nm == "LeftBalustradeTable":
				var tier := _infer_tier(n3.global_position.y)
				var aabb := PlazaBuilderScript.compute_node_aabb(n3)
				if aabb.size.y > 0.1:
					var gscale := Vector3(n3.global_transform.basis.x.length(), n3.global_transform.basis.y.length(), n3.global_transform.basis.z.length())
					var w_sz := aabb.size * gscale
					var w_center := n3.global_transform * aabb.get_center()
					_add_solid_box(nm, tier, w_sz, w_center, n3.global_rotation_degrees.y, true)
				continue

			# 5. Ambient Static Villagers (Layer 3 NPC collision capsule)
			if nm.begins_with("PlazaVillager_") or nm.begins_with("MidCliffVillager_") or nm.begins_with("HarborVillager_"):
				var cs_npc := CollisionShape3D.new()
				cs_npc.name = "Col_" + nm
				var cap := CapsuleShape3D.new()
				cap.radius = 0.28
				cap.height = 1.36
				cs_npc.shape = cap
				cs_npc.position = n3.global_position + Vector3(0.0, 0.68, 0.0)
				villager_body.add_child(cs_npc)
				continue

		for ch in cur.get_children():
			stack.append(ch)


func _collect_meshes_in(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		if cur is MeshInstance3D:
			out.append(cur as MeshInstance3D)
		for ch in cur.get_children():
			stack.append(ch)
	return out


func _infer_tier(y_val: float) -> String:
	if y_val >= 43.0:
		return "+46m"
	elif y_val >= 31.5:
		return "+34m"
	elif y_val >= 21.5:
		return "+24m"
	elif y_val >= 9.5:
		return "+12m"
	return "0m"


func _add_walk_box(cname: String, sz: Vector3, pos: Vector3, yaw_deg: float) -> CollisionShape3D:
	return _add_walk_basis(cname, sz, pos, Basis(Vector3.UP, deg_to_rad(yaw_deg)))


func _add_walk_basis(cname: String, sz: Vector3, pos: Vector3, basis: Basis) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	cs.name = "Walk_" + cname
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	cs.transform = Transform3D(basis, pos)
	walkable_body.add_child(cs)
	return cs


func _add_guard_box(cname: String, sz: Vector3, pos: Vector3, yaw_deg: float) -> CollisionShape3D:
	return _add_guard_basis(cname, sz, pos, Basis(Vector3.UP, deg_to_rad(yaw_deg)))


func _add_guard_basis(cname: String, sz: Vector3, pos: Vector3, basis: Basis) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	cs.name = "Guard_" + cname
	var final_sz := sz
	var final_pos := pos
	var is_underpass := cname.begins_with("PlazaNorth_RimE_Low") or cname.begins_with("WalkRailIn_2") or cname.begins_with("WalkRailOut_2") or cname.begins_with("WalkRail1_2_Corner") or cname.begins_with("WalkRail3In") or cname.begins_with("Stair_6m_12m") or cname.begins_with("Landing12mSW")
	var allow_tall := not is_underpass
	if allow_tall and sz.y <= 3.8:
		var target_h := 4.4 if pos.y < 12.0 else 7.6
		var new_h := maxf(sz.y, target_h)
		final_pos += basis.y * ((new_h - sz.y) * 0.5)
		final_sz.y = new_h
	var bs := BoxShape3D.new()
	bs.size = final_sz
	cs.shape = bs
	cs.transform = Transform3D(basis, final_pos)
	guardrail_body.add_child(cs)
	return cs


func _add_solid_box(cname: String, tier: String, sz: Vector3, pos: Vector3, yaw_deg: float, register_entity: bool) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	cs.name = "Solid_" + cname
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	cs.position = pos
	cs.rotation_degrees.y = yaw_deg
	solid_body.add_child(cs)
	if register_entity:
		registered_solid_entities.append({
			"id": cname,
			"tier": tier,
			"shape": "box",
			"pos": pos,
			"size": sz,
			"yaw": yaw_deg,
			"collider_rid": solid_body.get_rid(),
		})
	return cs


func _add_solid_cylinder(cname: String, tier: String, radius: float, height: float, pos: Vector3, register_entity: bool) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	cs.name = "Solid_" + cname
	var cy := CylinderShape3D.new()
	cy.radius = radius
	cy.height = height
	cs.shape = cy
	cs.position = pos
	solid_body.add_child(cs)
	if register_entity:
		registered_solid_entities.append({
			"id": cname,
			"tier": tier,
			"shape": "cylinder",
			"pos": pos,
			"radius": radius,
			"height": height,
			"yaw": 0.0,
			"collider_rid": solid_body.get_rid(),
		})
	return cs
