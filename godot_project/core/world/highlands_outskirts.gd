extends RefCounted

## Helper for HighlandsBuilder: Cross-Sea Bridge, Outskirts Zones 1..5,
## Outskirts chests/NPCs/anchors, and R36 CC0 PBR & Zone 4 Boss Arena upgrades.
## NOTE: Intentionally omits `class_name` to prevent cyclic preloads.

const _Props3D := preload("res://core/world/prop_3d_library.gd")
const _Trees3D := preload("res://core/world/tree_3d_library.gd")
const _Kit30 := preload("res://core/world/building_kit_r30.gd")

var _h: Node = null


func _init(host: Node = null) -> void:
	_h = host


func _build_cross_sea_bridge() -> void:
	var g: Node3D = _h._make_group("NorthSeaGrandBridge")
	var n_segs: int = 12
	var total_len: float = _h.BRIDGE_Z_START - _h.BRIDGE_Z_END
	var seg_len: float = total_len / float(n_segs)
	var half_w: float = _h.BRIDGE_WIDTH * 0.5
	var deck_thick: float = 0.48

	# 1. 12 contiguous tilted cobble deck slabs + side fascia + 1.08m parapet guardrails
	for si in range(n_segs):
		var zs: float = _h.BRIDGE_Z_START - float(si) * seg_len
		var zn: float = _h.BRIDGE_Z_START - float(si + 1) * seg_len + 0.004
		var ys: float = _h._bridge_deck_y(zs)
		var yn: float = _h._bridge_deck_y(zn)

		_h._add_sloped_z_slab(
			g, "Bridge_DeckSlab_%d" % si,
			-half_w, half_w, zs, zn, ys, yn, ys - deck_thick, yn - deck_thick,
			"cobble_street", 3.6, Color(1.01, 0.99, 0.95), _h.LAYER_WALKABLE
		)

		for sgn: float in [-1.0, 1.0]:
			var tag: String = "W" if sgn < 0.0 else "E"
			var fx0: float = -4.22 if sgn < 0.0 else 4.02
			var fx1: float = -4.02 if sgn < 0.0 else 4.22
			_h._add_sloped_z_slab(
				g, "Bridge_Fascia%s_%d" % [tag, si],
				fx0, fx1, zs, zn, ys + 0.02, yn + 0.02, ys - 0.56, yn - 0.56,
				"curb_stone", 2.8, Color(0.95, 0.93, 0.89), _h.LAYER_SOLID
			)

			var px0: float = -3.96 if sgn < 0.0 else 3.64
			var px1: float = -3.64 if sgn < 0.0 else 3.96
			_h._add_sloped_z_slab(
				g, "Bridge_Guardrail%s_%d" % [tag, si],
				px0, px1, zs, zn, ys + 0.94, yn + 0.94, ys, yn,
				"stone_foundation", 2.8, Color(0.96, 0.94, 0.90), _h.LAYER_SOLID | _h.LAYER_GUARDRAIL
			)

			var r_sb := StaticBody3D.new()
			r_sb.name = "Bridge_RailGuardTall_%s_%d" % [tag, si]
			r_sb.collision_layer = _h.LAYER_GUARDRAIL
			r_sb.collision_mask = 0
			r_sb.position = Vector3(sgn * 3.80, (ys + yn) * 0.5 + 2.08, (zs + zn) * 0.5)
			var r_cs := CollisionShape3D.new()
			var r_bx := BoxShape3D.new()
			r_bx.size = Vector3(0.36, 2.35, seg_len + 0.14)
			r_cs.shape = r_bx
			r_sb.add_child(r_cs)
			g.add_child(r_sb)
			_h._mats._register_collider_for_batch(r_sb, true)
			var cx0: float = -4.04 if sgn < 0.0 else 3.60
			var cx1: float = -3.60 if sgn < 0.0 else 4.04
			_h._add_sloped_z_slab(
				g, "Bridge_RailCap%s_%d" % [tag, si],
				cx0, cx1, zs, zn, ys + 1.08, yn + 1.08, ys + 0.94, yn + 0.94,
				"curb_stone", 2.4, Color(1.03, 1.00, 0.95), _h.LAYER_SOLID | _h.LAYER_GUARDRAIL
			)

	# 2. 4 Monumental Stone Piers grounded in seabed (-4.25m) with triangular Cutwaters
	var pier_zs: Array[float] = [-104.0, -116.5, -129.0, -141.5]
	_h._bridge_pier_count = pier_zs.size()
	for pi in range(pier_zs.size()):
		var pz: float = pier_zs[pi]
		var dy: float = _h._bridge_deck_y(pz)
		var pier_top: float = dy - 0.52

		_h._add_grounded_box(
			g, "BridgePier_Footing_%d" % pi,
			-4.65, 4.65, pz - 1.45, pz + 1.45, _h.SEABED_Y, -0.80,
			"water_stone_moss", 3.6, Color(0.84, 0.88, 0.88), _h.LAYER_SOLID
		)
		_h._add_grounded_box(
			g, "BridgePier_Shaft_%d" % pi,
			-4.30, 4.30, pz - 1.10, pz + 1.10, -0.74, pier_top,
			"stone_foundation", 3.6, Color(0.94, 0.92, 0.88), _h.LAYER_SOLID
		)
		for sgn: float in [-1.0, 1.0]:
			var tag: String = "W" if sgn < 0.0 else "E"
			var cx: float = sgn * 5.20
			_h._mats.add_solid_prop_box(
				g, "BridgePier_Cutwater%s_%d" % [tag, pi],
				Vector3(cx, (-4.20 + 2.60) * 0.5, pz), Vector3(1.10, 2.60 - (-4.20), 1.30),
				Vector3(0.0, 45.0, 0.0), "water_stone_moss", 2.8, Color(0.82, 0.86, 0.86), _h.LAYER_SOLID, true
			)
			_h._mats.add_solid_prop_box(
				g, "BridgePier_CutCap%s_%d" % [tag, pi],
				Vector3(cx, 2.80, pz), Vector3(1.24, 0.36, 1.44),
				Vector3(0.0, 45.0, 0.0), "curb_stone", 2.4, Color(0.98, 0.95, 0.90), _h.LAYER_SOLID, true
			)
			# Lamp-pillar corbel + 3D stone lamp-pillar + banner
			var lx: float = sgn * 3.84
			_h._mats.add_solid_prop_box(
				g, "BridgeLampPillar_%s_%d" % [tag, pi],
				Vector3(lx, dy + 1.15, pz), Vector3(0.56, 2.46, 0.56), Vector3.ZERO,
				"curb_stone", 2.0, Color(0.99, 0.96, 0.91), _h.LAYER_SOLID | _h.LAYER_GUARDRAIL, true
			)
			var c_l: int = g.get_child_count()
			_Props3D.add_3d_lantern(g, _h._mats, "BridgeLantern_%s_%d" % [tag, pi], Vector3(lx, dy + 2.38, pz), 0.50, 0.62, 1.65, true)
			for ci in range(c_l, g.get_child_count()):
				_h._rename_child_meshes_prefix(g.get_child(ci), "Lantern_")
			if (pi % 2 == 0 and sgn < 0.0) or (pi % 2 == 1 and sgn > 0.0):
				var bl: OmniLight3D = OmniLight3D.new()
				bl.name = "BridgeLight_%s_%d" % [tag, pi]
				bl.position = Vector3(lx, dy + 2.68, pz)
				bl.light_color = Color("#FFD288")
				bl.light_energy = 1.50
				bl.omni_range = 13.5
				bl.omni_attenuation = 1.25
				bl.shadow_enabled = false
				g.add_child(bl)
				_h._register_light(bl, true, 0.06, float(pi) * 1.1)
			if pi in [1, 2]:
				var c_b: int = g.get_child_count()
				_Kit30.add_pennant_banner(g, _h._mats, "BridgeBanner_%s_%d" % [tag, pi], Vector3(sgn * 4.42, dy + 0.50, pz), 0.76, 1.55, 90.0 * -sgn, "crimson_gold", true)
				for ci in range(c_b, g.get_child_count()):
					_h._rename_child_meshes_prefix(g.get_child(ci), "Banner_")
		_h._record_audit("bridge_pier_%d" % pi, "landmark", Vector3(0.0, -0.80, pz), Vector3(8.6, 9.0, 2.2), -0.80, g)

	# 3. 5 Smooth Continuous Stone Arch Spans under the bridge deck (11 convex voussoirs per span, 0 gaps, 0 ZF2)
	var span_bounds: Array[float] = [-91.50, -104.0, -116.5, -129.0, -141.5, -153.80]
	for ai in range(span_bounds.size() - 1):
		var z_a: float = -93.00 if ai == 0 else (span_bounds[ai] - 0.85)
		var z_b: float = -153.65 if ai == (span_bounds.size() - 2) else (span_bounds[ai + 1] + 0.85)
		var span_len: float = absf(z_b - z_a)
		var max_rise: float = 3.25
		for si_c in range(21):
			var tc: float = float(si_c) / 20.0
			var sc: float = sin(tc * PI)
			if sc > 0.05:
				var zc_chk: float = z_a - tc * span_len
				var deck_bot_c: float = _h._bridge_deck_y(zc_chk) - 0.48
				max_rise = minf(max_rise, (deck_bot_c - 0.08 - 0.28 - 5.35) / sc)
		var arch_segs: int = 11
		for vi in range(arch_segs):
			var t0: float = float(vi) / float(arch_segs)
			var t1: float = float(vi + 1) / float(arch_segs)
			var z0: float = z_a - t0 * span_len
			var y0: float = 5.35 + max_rise * sin(t0 * PI)
			var dy0: float = max_rise * PI * cos(t0 * PI)
			var nl0: float = sqrt(span_len * span_len + dy0 * dy0)
			var ny0: float = span_len / nl0
			var nz0: float = dy0 / nl0
			var z0_bot: float = z0 - 0.28 * nz0
			var y0_bot: float = y0 - 0.28 * ny0
			var z0_top: float = z0 + 0.28 * nz0
			var y0_top: float = y0 + 0.28 * ny0

			var z1: float = z_a - t1 * span_len
			var y1: float = 5.35 + max_rise * sin(t1 * PI)
			var dy1: float = max_rise * PI * cos(t1 * PI)
			var nl1: float = sqrt(span_len * span_len + dy1 * dy1)
			var ny1: float = span_len / nl1
			var nz1: float = dy1 / nl1
			var z1_bot: float = z1 - 0.28 * nz1
			var y1_bot: float = y1 - 0.28 * ny1
			var z1_top: float = z1 + 0.28 * nz1
			var y1_top: float = y1 + 0.28 * ny1

			for sgn: float in [-1.0, 1.0]:
				var x0: float = sgn * 3.68 - 0.32
				var x1: float = sgn * 3.68 + 0.32
				var pts: Array[Vector3] = [
					Vector3(x0, y1_bot, z1_bot),
					Vector3(x1, y1_bot, z1_bot),
					Vector3(x1, y1_top, z1_top),
					Vector3(x0, y1_top, z1_top),
					Vector3(x0, y0_bot, z0_bot),
					Vector3(x1, y0_bot, z0_bot),
					Vector3(x1, y0_top, z0_top),
					Vector3(x0, y0_top, z0_top),
				]
				_h._build_convex_8pt_prism(
					g, "BridgeArch_Rib_%d_%d_%d" % [ai, vi, int(sgn)],
					pts, "curb_stone", 2.4, Color(0.95, 0.92, 0.87), _h.LAYER_SOLID, true
				)

	# 4. Bridgehead Stone Guardhouse Gateposts at z = -154.5m (bookending NorthPromBannerArch_152 cleanly in cam04 sky)
	for sgn_g: float in [-1.0, 1.0]:
		var gtag: String = "W" if sgn_g < 0.0 else "E"
		var gx: float = sgn_g * 5.45
		var gz: float = -154.50
		_h._mats.add_solid_prop_box(g, "BridgeheadPlinth_%s" % gtag, Vector3(gx, _h.BASE_Y + 0.22, gz), Vector3(1.62, 0.52, 1.62), Vector3.ZERO, "curb_stone", 2.4, Color.WHITE, _h.LAYER_SOLID, true)
		_h._mats.add_solid_prop_box(g, "BridgeheadPillar_%s" % gtag, Vector3(gx, _h.BASE_Y + 2.02, gz), Vector3(1.36, 3.12, 1.36), Vector3.ZERO, "stone_foundation", 3.0, Color.WHITE, _h.LAYER_SOLID, true)
		_h._mats.add_solid_prop_box(g, "BridgeheadCornice_%s" % gtag, Vector3(gx, _h.BASE_Y + 3.70, gz), Vector3(1.62, 0.26, 1.62), Vector3.ZERO, "curb_stone", 2.4, Color(0.98, 0.95, 0.90), _h.LAYER_SOLID, true)
		var c_t: int = g.get_child_count()
		_Props3D.add_3d_conical_turret(g, _h._mats, "BridgeheadCap_%s" % gtag, Vector3(gx, _h.BASE_Y + 3.83, gz), Vector3(0.66, 0.52, 0.66), 22.5, "roof_terracotta", Color(1.0, 0.94, 0.88))
		for ci in range(c_t, g.get_child_count()):
			_h._rename_child_meshes_prefix(g.get_child(ci), "Roof_")
		var c_l2: int = g.get_child_count()
		_Props3D.add_3d_lantern(g, _h._mats, "BridgeheadLantern_%s" % gtag, Vector3(gx - sgn_g * 0.84, _h.BASE_Y + 2.75, gz), 0.44, 0.54, 1.55, true)
		_h._mats.add_solid_prop_box(g, "BridgeheadLanternBracket_%s" % gtag, Vector3(gx - sgn_g * 0.72, _h.BASE_Y + 3.04, gz), Vector3(0.32, 0.08, 0.09), Vector3.ZERO, "timber_beam_dark", 1.2, Color(0.24, 0.22, 0.20), 0, true).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for ci in range(c_l2, g.get_child_count()):
			_h._rename_child_meshes_prefix(g.get_child(ci), "Lantern_")
		var c_b2: int = g.get_child_count()
		_Kit30.add_pennant_banner(g, _h._mats, "BridgeheadBanner_%s" % gtag, Vector3(gx, _h.BASE_Y + 2.02, gz + 0.78), 0.70, 1.35, 0.0, "crimson_gold", true)
		for ci in range(c_b2, g.get_child_count()):
			_h._rename_child_meshes_prefix(g.get_child(ci), "Banner_")
		_h._record_audit("bridgehead_post_" + gtag.to_lower(), "prop", Vector3(gx, _h.BASE_Y, gz), Vector3(1.62, 4.1, 1.62), _h.BASE_Y, g)

	var mid_br_y: float = _h._bridge_deck_y(-123.50)
	_h._record_audit("bridge_north_sea_grand", "landmark", Vector3(0.0, mid_br_y, -123.50), Vector3(_h.BRIDGE_WIDTH, 1.6, total_len), mid_br_y, g)


# ---------------------------------------------------------------------------
# B. Grounded North Outskirts Mainland Plateaus & Coastline (0 ZF2!)
# ---------------------------------------------------------------------------


func _build_mainland_plateaus_and_coast() -> void:
	var g: Node3D = _h._make_group("Outskirts_MainlandGround")

	# 1. Central 6.4m Cobble Highway & Ruins Forecourt Plaza (Y = 9.025m) + North Bridgehead Abutment (100% disjoint!)
	_h._add_grounded_box(g, "Outskirts_Highway_Road", -3.20, 3.20, -223.80, -153.84, _h.BASE_Y - 0.55, _h.BASE_Y + 0.025, "cobble_street", 3.8, Color(1.01, 0.99, 0.96), _h.LAYER_WALKABLE)
	_h._add_grounded_box(g, "BridgeNorthAbutment_RoadUnder", -3.20, 3.20, -155.50, -153.50, -3.74, _h.BASE_Y - 0.60, "stone_foundation", 3.6, Color(0.92, 0.90, 0.86), _h.LAYER_SOLID)
	_h._add_grounded_box(g, "BridgeNorthAbutment_Core", -4.26, 4.26, -153.46, -152.50, -3.74, _h.BASE_Y - 0.60, "stone_foundation", 3.6, Color(0.92, 0.90, 0.86), _h.LAYER_SOLID)
	for sgn_w: float in [-1.0, 1.0]:
		var wtag: String = "W" if sgn_w < 0.0 else "E"
		var wx0: float = -7.20 if sgn_w < 0.0 else 4.32
		var wx1: float = -4.32 if sgn_w < 0.0 else 7.20
		_h._add_grounded_box(g, "BridgeNorthWing_%s" % wtag, wx0, wx1, -153.46, -152.50, -3.74, 8.92, "stone_foundation", 3.6, Color(0.92, 0.90, 0.86), _h.LAYER_SOLID)
		_h._add_grounded_box(g, "BridgeNorthWingCope_%s" % wtag, wx0, wx1, -153.46, -152.46, 8.92, 9.08, "curb_stone", 2.8, Color(0.98, 0.95, 0.90), _h.LAYER_SOLID)
	_h._add_grounded_box(g, "Outskirts_RuinsFootApron_Plaza", -12.00, 12.00, -235.96, -223.84, _h.SEABED_Y, _h.BASE_Y + 0.025, "plaza_flagstone", 3.8, Color(1.03, 1.00, 0.95), _h.LAYER_WALKABLE)

	# 2. West Base Meadow & Trail to Ruins (Y = 9.000m, clear of Wheat T1 x <= -37.0) with organic road-shoulder blend
	var road_blend_mat: Material = _h._get_r41_terrain_mat(Vector4(0.0, -153.5, 0.0, -224.0), 3.30, 1.0)
	var wb_mi: MeshInstance3D = _h._add_grounded_box(g, "Outskirts_WestBase_Ground", -88.00, -3.24, -183.96, -153.50, _h.SEABED_Y, _h.BASE_Y, "grass_terrace_wheat", 4.4, Color(0.98, 1.02, 0.94), _h.LAYER_WALKABLE)
	if wb_mi != null and road_blend_mat != null:
		_h._mats.mark_no_batch(wb_mi)
		wb_mi.material_override = road_blend_mat
	var wt_mi: MeshInstance3D = _h._add_grounded_box(g, "Outskirts_WestTrailN_Ground", -36.96, -3.24, -223.80, -184.00, _h.SEABED_Y, _h.BASE_Y, "grass_terrace_wheat", 4.4, Color(0.98, 1.02, 0.94), _h.LAYER_WALKABLE)
	if wt_mi != null and road_blend_mat != null:
		_h._mats.mark_no_batch(wt_mi)
		wt_mi.material_override = road_blend_mat
	_h._add_grounded_box(g, "Outskirts_WestTrailRuin_Ground", -36.96, -12.04, -235.96, -223.84, _h.SEABED_Y, _h.BASE_Y, "grass_terrace_wheat", 4.4, Color(0.98, 1.02, 0.94), _h.LAYER_WALKABLE)

	# 3. Tier 1 & Tier 2 Wheat Terraces + Western Shoulder + Lush NW Ridge
	_h._add_grounded_box(g, "Outskirts_WheatT1_South_Ground", -86.00, -37.00, -215.96, -184.00, _h.SEABED_Y, _h.WHEAT_T1_Y, "grass_terrace_wheat", 4.4, Color(1.00, 1.03, 0.92), _h.LAYER_WALKABLE)
	_h._add_grounded_box(g, "Outskirts_WheatT1_NE_Ground", -50.96, -37.00, -248.00, -216.00, _h.SEABED_Y, _h.WHEAT_T1_Y, "grass_terrace_wheat", 4.4, Color(1.00, 1.03, 0.92), _h.LAYER_WALKABLE)
	_h._add_grounded_box(g, "Outskirts_WheatT2_Ground", -86.00, -51.00, -248.00, -216.00, _h.SEABED_Y, _h.WHEAT_T2_Y, "grass_terrace_wheat", 4.4, Color(1.02, 1.04, 0.90), _h.LAYER_WALKABLE)
	_h._add_grounded_box(g, "Outskirts_WestShoulder_Ground", -88.00, -86.04, -248.00, -184.00, _h.SEABED_Y, _h.BASE_Y, "cliff_rock_strata", 4.8, Color(0.84, 0.86, 0.85), _h.LAYER_WALKABLE)
	_h._add_grounded_box(g, "Outskirts_NW_Ridge_Ground", -88.00, -34.04, -290.00, -248.04, _h.SEABED_Y, 12.60, "grass_terrace_wheat", 4.8, Color(0.95, 1.00, 0.90), _h.LAYER_WALKABLE)

	# 4. East Woods Banks & Carved Brook Channel (z = -246..-153.5)
	_build_east_brook_and_bank_slabs(g)

	# 5. NE Brook Spring Ridge & Vista Overlook Plateau
	_h._add_grounded_box(g, "Outskirts_BrookSpring_Ground", 34.04, 88.00, -290.00, -246.04, _h.SEABED_Y, 11.60, "grass_terrace_wheat", 4.8, Color(0.94, 0.99, 0.90), _h.LAYER_WALKABLE)
	_h._add_grounded_box(g, "Outskirts_VistaOverlook_Plaza", 53.80, 64.50, -163.50, -153.50, _h.SEABED_Y, _h.VISTA_Y, "plaza_flagstone", 3.6, Color(1.03, 1.00, 0.95), _h.LAYER_WALKABLE)

	# 6. Zone 4 Ancient Ruins Courtyard + Grass Wings
	_h._add_grounded_box(g, "Outskirts_RuinsCourtyard_Plaza", -24.00, 24.00, -268.00, -236.00, _h.SEABED_Y, _h.RUINS_Y, "plaza_flagstone", 4.0, Color(1.01, 0.99, 0.94), _h.LAYER_WALKABLE)
	_h._add_grounded_box(g, "Outskirts_RuinsWingW_Ground", -34.00, -24.04, -276.00, -236.00, _h.SEABED_Y, _h.RUINS_Y, "grass_terrace_wheat", 4.4, Color(0.96, 1.00, 0.92), _h.LAYER_WALKABLE)
	_h._add_grounded_box(g, "Outskirts_RuinsWingE_Ground", 24.04, 34.00, -276.00, -236.00, _h.SEABED_Y, _h.RUINS_Y, "grass_terrace_wheat", 4.4, Color(0.96, 1.00, 0.92), _h.LAYER_WALKABLE)
	_h._add_grounded_box(g, "Outskirts_RuinsNorth_Ground", -24.00, 24.00, -276.00, -268.04, _h.SEABED_Y, _h.RUINS_Y, "grass_terrace_wheat", 4.4, Color(0.96, 1.00, 0.92), _h.LAYER_WALKABLE)

	# 7. Zone 5 North Pass Plateau + Short Connecting Ramp
	_h._add_sloped_z_slab(
		g, "Outskirts_NorthPass_Ramp",
		-4.40, 4.40, -276.04, -279.00, _h.RUINS_Y, _h.PASS_Y, 10.60, 10.60,
		"cobble_street", 3.6, Color(1.01, 0.99, 0.95), _h.LAYER_WALKABLE
	)
	_h._add_grounded_box(g, "Outskirts_NorthPassPath_Road", -4.40, 4.40, -290.00, -279.04, _h.SEABED_Y, _h.PASS_Y, "cobble_street", 3.6, Color(1.01, 0.99, 0.95), _h.LAYER_WALKABLE)
	_h._add_grounded_box(g, "Outskirts_NorthPassWingW_Ground", -34.00, -4.44, -290.00, -276.04, _h.SEABED_Y, _h.PASS_Y, "dirt_path_moss", 4.2, Color(0.94, 0.92, 0.88), _h.LAYER_WALKABLE)
	_h._add_grounded_box(g, "Outskirts_NorthPassWingE_Ground", 4.44, 34.00, -290.00, -276.04, _h.SEABED_Y, _h.PASS_Y, "dirt_path_moss", 4.2, Color(0.94, 0.92, 0.88), _h.LAYER_WALKABLE)

	# 8. Coastal Sea-Cliff Masonry/Strata Apron & Sea Boulder Outcrops along z = -153.5m (y_bot >= -3.74 -> 0 ZF2 w/ seabed)
	for c_spec: Array in [
		[-88.0, -7.26, "W"],
		[7.26, 47.6, "ME"],
		[64.6, 88.0, "E"],
	]:
		_h._add_grounded_box(
			g, "Outskirts_CoastalMainlandCliff_%s" % str(c_spec[2]),
			float(c_spec[0]), float(c_spec[1]), -153.46, -152.96, -3.74, 8.92,
			"cliff_rock_strata", 4.8, Color(0.84, 0.86, 0.84), _h.LAYER_SOLID
		)
		_h._add_grounded_box(
			g, "Outskirts_CoastalCliffLedge_%s" % str(c_spec[2]),
			float(c_spec[0]), float(c_spec[1]), -152.92, -151.70, -3.70, 3.10,
			"cliff_rock_strata", 4.8, Color(0.76, 0.79, 0.80), _h.LAYER_SOLID
		)
	var sea_boulders: Array[Array] = [
		[-78.0, -150.5, Vector3(1.6, 1.4, 1.5), 22.0, true],
		[-60.0, -150.6, Vector3(1.4, 1.2, 1.3), -34.0, false],
		[-42.0, -150.4, Vector3(1.8, 1.5, 1.6), 48.0, true],
		[-24.0, -150.6, Vector3(1.5, 1.3, 1.4), -15.0, false],
		[-11.5, -150.4, Vector3(1.3, 1.2, 1.3), 65.0, true],
		[ 12.0, -150.5, Vector3(1.4, 1.2, 1.3), -42.0, true],
		[ 28.0, -150.6, Vector3(1.7, 1.4, 1.5), 18.0, false],
		[ 41.5, -150.4, Vector3(1.5, 1.3, 1.4), -68.0, true],
		[ 69.5, -150.5, Vector3(1.6, 1.4, 1.5), 35.0, true],
		[ 82.0, -150.6, Vector3(1.8, 1.6, 1.6), -25.0, false],
	]
	for sbi in range(sea_boulders.size()):
		var sb_d: Array = sea_boulders[sbi]
		var bx: float = float(sb_d[0])
		var bz: float = float(sb_d[1])
		_h._add_grounded_box(
			g, "CoastSeaBoulderPedestal_%d" % sbi,
			bx - 0.90, bx + 0.90, bz - 0.90, bz + 0.90, _h.SEABED_Y - 0.24, _h.WATER_Y + 0.05,
			"water_stone_moss", 3.2, Color(0.50, 0.56, 0.56), _h.LAYER_SOLID
		)
		_h._add_outskirts_boulder(
			g, "CoastSeaBoulder_%d" % sbi,
			Vector3(bx, _h.WATER_Y - 0.15, bz),
			sb_d[2] as Vector3, float(sb_d[3]), bool(sb_d[4]), _h.WATER_Y + 0.8, _h.WATER_Y
		)

	# 9. Highway Milestone Signpost & Roadside Curbs/Lanterns + Low North Meadow Grassy Mounds (cam04)
	_build_highway_details(g)
	for m_spec: Array in [
		["Outskirts_MeadowMound_W1", Vector3(-16.5, _h.BASE_Y - 0.14, -157.8), Vector3(4.6, 0.44, 3.4), 18.0],
		["Outskirts_MeadowMound_W2", Vector3(-23.8, _h.BASE_Y - 0.16, -163.5), Vector3(5.4, 0.52, 4.2), -24.0],
		["Outskirts_MeadowMound_E1", Vector3( 15.8, _h.BASE_Y - 0.14, -157.4), Vector3(4.4, 0.42, 3.6), -16.0],
		["Outskirts_MeadowMound_E2", Vector3( 23.5, _h.BASE_Y - 0.16, -163.0), Vector3(5.2, 0.48, 4.0),  28.0],
	]:
		var mm := MeshInstance3D.new()
		mm.name = str(m_spec[0])
		var sm := SphereMesh.new(); sm.radius = 0.5; sm.height = 1.0; sm.radial_segments = 12; sm.rings = 6
		mm.mesh = sm
		mm.position = m_spec[1] as Vector3
		mm.scale = m_spec[2] as Vector3
		mm.rotation_degrees.y = float(m_spec[3])
		mm.material_override = _h._get_r41_terrain_mat(Vector4(0.0, -153.5, 0.0, -290.0), 3.6, 0.0)
		mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(mm)
		_h._mats.mark_no_batch(mm)


func _build_east_brook_and_bank_slabs(parent: Node3D) -> void:
	# Exact disjoint Z strips matching brook_cx(z) with >= 0.04m XZ clearance on all seams
	var z_strips: Array[Array] = [
		[-153.50, -163.50,  3.24, 64.54, true],
		[-163.54, -166.00,  3.24, -999.0, false],
		[-166.04, -173.00,  3.24, -999.0, false],
		[-173.04, -180.00,  3.24, -999.0, false],
		[-180.04, -183.96,  3.24, -999.0, false],
		[-184.00, -223.80,  3.24, -999.0, false],
		[-223.84, -235.96, 12.04, -999.0, false],
		[-236.00, -246.00, 34.04, -999.0, false],
	]
	for si in range(z_strips.size()):
		var zs: Array = z_strips[si]
		var z_s: float = float(zs[0])
		var z_n: float = float(zs[1])
		var x_min_w: float = float(zs[2])
		var east_start_override: float = float(zs[3])
		var skip_vista: bool = bool(zs[4])

		var cx_s: float = _h._brook_cx(z_s)
		var cx_n: float = _h._brook_cx(z_n)
		var wb_x1_s: float = cx_s - 2.30
		var wb_x1_n: float = cx_n - 2.30

		# West Bank slab (blends organically with north cobble highway shoulder)
		var wb_pts: Array[Vector3] = [
			Vector3(x_min_w, _h.SEABED_Y, z_n), Vector3(wb_x1_n, _h.SEABED_Y, z_n),
			Vector3(wb_x1_n, _h.BASE_Y, z_n), Vector3(x_min_w, _h.BASE_Y, z_n),
			Vector3(x_min_w, _h.SEABED_Y, z_s), Vector3(wb_x1_s, _h.SEABED_Y, z_s),
			Vector3(wb_x1_s, _h.BASE_Y, z_s), Vector3(x_min_w, _h.BASE_Y, z_s),
		]
		var ewb_mi: MeshInstance3D = _h._build_convex_8pt_prism(parent, "Outskirts_EastWestBank_Ground_%d" % si, wb_pts, "grass_terrace_wheat", 4.4, Color(0.98, 1.02, 0.94), _h.LAYER_WALKABLE, true)
		if ewb_mi != null and si <= 5:
			_h._mats.mark_no_batch(ewb_mi)
			ewb_mi.material_override = _h._get_r41_terrain_mat(Vector4(0.0, -153.5, 0.0, -224.0), 3.30, 1.0)

		# Brook Bed slab (bottom -4.15m != -4.25m and 0.04m XZ gap -> 0 ZF2)
		var bb_pts: Array[Vector3] = [
			Vector3(cx_n - 2.26, -4.15, z_n), Vector3(cx_n + 2.26, -4.15, z_n),
			Vector3(cx_n + 2.26, _h.BROOK_BED_Y, z_n), Vector3(cx_n - 2.26, _h.BROOK_BED_Y, z_n),
			Vector3(cx_s - 2.26, -4.15, z_s), Vector3(cx_s + 2.26, -4.15, z_s),
			Vector3(cx_s + 2.26, _h.BROOK_BED_Y, z_s), Vector3(cx_s - 2.26, _h.BROOK_BED_Y, z_s),
		]
		_h._build_convex_8pt_prism(parent, "Outskirts_BrookBed_Ground_%d" % si, bb_pts, "water_stone_moss", 3.6, Color(0.55, 0.64, 0.62), _h.LAYER_WALKABLE, true)

		# East Bank slab (splits cleanly around VistaOverlook x in [53.80, 64.50] for z in [-163.5, -153.5])
		var eb_x0_s: float = east_start_override if skip_vista else (cx_s + 2.30)
		var eb_x0_n: float = east_start_override if skip_vista else (cx_n + 2.30)
		var eb_pts: Array[Vector3] = [
			Vector3(eb_x0_n, _h.SEABED_Y, z_n), Vector3(88.00, _h.SEABED_Y, z_n),
			Vector3(88.00, _h.BASE_Y, z_n), Vector3(eb_x0_n, _h.BASE_Y, z_n),
			Vector3(eb_x0_s, _h.SEABED_Y, z_s), Vector3(88.00, _h.SEABED_Y, z_s),
			Vector3(88.00, _h.BASE_Y, z_s), Vector3(eb_x0_s, _h.BASE_Y, z_s),
		]
		_h._build_convex_8pt_prism(parent, "Outskirts_EastEastBank_Ground_%d" % si, eb_pts, "grass_terrace_wheat", 4.4, Color(0.98, 1.02, 0.94), _h.LAYER_WALKABLE, true)

		if skip_vista:
			# Narrow coastal green margin between brook east bank (52.30) and vista west cliff (53.76)
			_h._add_grounded_box(parent, "Outskirts_VistaWestLip_Ground", 52.30, 53.76, -163.50, -153.50, _h.SEABED_Y, _h.BASE_Y, "water_stone_moss", 3.6, Color(0.76, 0.82, 0.78), _h.LAYER_WALKABLE)


func _build_highway_details(parent: Node3D) -> void:
	# Organic irregular weathered verge fieldstones & flowering grass-tuft clusters straddling road-to-grass border (cam04)
	var v_rng := RandomNumberGenerator.new()
	v_rng.seed = 42041
	var verge_spans: Array[Array] = [
		[-155.0, -164.5],
		[-173.5, -196.0],
		[-204.0, -222.5],
	]
	var stone_idx: int = 0
	var shrub_xfs: Array[Transform3D] = []
	var shrub_cols: Array[Color] = []
	var shrub_pal: Array[Color] = [
		Color(0.84, 0.94, 0.72),
		Color(0.92, 0.90, 0.70),
		Color(0.76, 0.88, 0.68),
	]
	for vs: Array in verge_spans:
		var z_cur: float = float(vs[0])
		var z_end: float = float(vs[1])
		while z_cur > z_end:
			for sx_sgn: float in [-1.0, 1.0]:
				if v_rng.randf() > 0.24:
					var st_len: float = v_rng.randf_range(0.55, 1.15)
					var st_w: float = v_rng.randf_range(0.24, 0.44)
					var st_x: float = sx_sgn * v_rng.randf_range(3.22, 3.68)
					var st_z: float = z_cur - v_rng.randf_range(0.15, 0.95)
					var st_mi: MeshInstance3D = _h._mats.add_solid_prop_box(
						parent, "HighwayVergeStone_%d" % stone_idx,
						Vector3(st_x, _h.BASE_Y + 0.024, st_z),
						Vector3(st_w, 0.07, st_len),
						Vector3(0.0, v_rng.randf_range(-24.0, 24.0), 0.0),
						"water_stone_moss" if (stone_idx % 3 == 0) else "curb_stone",
						1.8, Color(0.88, 0.88, 0.82), 0, false
					)
					st_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					st_mi.visibility_range_end = 86.0
					stone_idx += 1
				if v_rng.randf() > 0.35:
					var sh_x: float = sx_sgn * v_rng.randf_range(3.38, 4.45)
					var sh_z: float = z_cur - v_rng.randf_range(0.0, 1.45)
					var sc: float = v_rng.randf_range(0.32, 0.56)
					var bs := Basis(Vector3.UP, v_rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc * v_rng.randf_range(0.75, 1.05), sc))
					shrub_xfs.append(Transform3D(bs, Vector3(sh_x, _h.BASE_Y - 0.03, sh_z)))
					shrub_cols.append(shrub_pal[shrub_xfs.size() % shrub_pal.size()])
			z_cur -= v_rng.randf_range(1.35, 2.05)
	if not shrub_xfs.is_empty():
		Tree3DLibrary.add_3d_grove_multimesh(parent, _h._mats, "HighwayVergeShrubs_MMI", "shrub", shrub_xfs, shrub_cols, 88.0)

	# Wilderness stone cairns & timber wayposts (asymmetrically staggered along z=-162..-214)
	_h._add_wilderness_stone_cairn(parent, "OutskirtsCairn_SW", Vector3(-4.55, _h.BASE_Y, -162.6), 1.08,  18.0, true)
	_h._add_wilderness_stone_cairn(parent, "OutskirtsCairn_SE", Vector3( 4.35, _h.BASE_Y, -169.8), 0.94, -24.0, false)
	_h._add_wilderness_stone_cairn(parent, "OutskirtsCairn_MW", Vector3(-4.25, _h.BASE_Y, -182.8), 1.00,  42.0, false)
	_h._add_wilderness_stone_cairn(parent, "OutskirtsCairn_ME", Vector3( 4.45, _h.BASE_Y, -190.2), 1.12, -16.0, true)
	_h._add_wilderness_stone_cairn(parent, "OutskirtsCairn_NW", Vector3(-4.40, _h.BASE_Y, -206.0), 0.96,  28.0, false)
	_h._add_wilderness_stone_cairn(parent, "OutskirtsCairn_NE", Vector3( 4.25, _h.BASE_Y, -214.0), 1.06, -36.0, true)

	# Wooden directional milestone signpost
	var ms_pos: Vector3 = Vector3(4.65, _h.BASE_Y, -160.2)
	var ms: Node3D = Node3D.new()
	ms.name = "OutskirtsMilestoneSign"
	ms.position = ms_pos
	parent.add_child(ms)
	_h._mats.add_solid_cylinder(ms, "SignPost", Vector3(0.0, -0.04, 0.0), 0.12, 2.48, "timber_beam_dark", 8, 1.8, Color.WHITE, _h.LAYER_SOLID, true)
	_h._mats.add_solid_prop_box(ms, "SignArmE", Vector3(0.55, 2.10, 0.0), Vector3(1.10, 0.28, 0.10), Vector3(0.0, -14.0, 0.0), "wood_oak_furniture", 1.2, Color(0.98, 0.90, 0.74), _h.LAYER_SOLID, true)
	_h._mats.add_solid_prop_box(ms, "SignArmW", Vector3(-0.55, 1.72, 0.0), Vector3(1.10, 0.28, 0.10), Vector3(0.0, 12.0, 0.0), "wood_oak_furniture", 1.2, Color(0.95, 0.87, 0.71), _h.LAYER_SOLID, true)
	_h._record_audit("outskirts_milestone_sign", "prop", ms_pos, Vector3(1.4, 2.5, 0.4), _h.BASE_Y, ms)


# ---------------------------------------------------------------------------
# C1. Zone 1 — Bridgehead Caravan Waystation (x=-30..+30, z=-153.5..-192)
# ---------------------------------------------------------------------------


func _build_zone1_caravan_waystation() -> void:
	var g: Node3D = _h._make_group("Zone1_CaravanWaystation")

	# East Caravan Camp: covered merchant wagon + 2 tents + campfire + benches + crates
	_build_merchant_wagon(g, Vector3(20.5, _h.BASE_Y, -173.5), -28.0)
	_h._build_canvas_tent(g, "CaravanTent_N", Vector3(14.5, _h.BASE_Y, -166.5), 35.0, "awning_red_cream")
	_h._build_canvas_tent(g, "CaravanTent_S", Vector3(23.5, _h.BASE_Y, -179.0), -145.0, "awning_teal_gold")
	_build_campfire_ring(g, Vector3(16.8, _h.BASE_Y, -174.2))

	# Log benches & cargo barrels around camp
	_h._build_log_bench(g, "CampBench_W", Vector3(14.6, _h.BASE_Y, -174.2), 92.0)
	_h._build_log_bench(g, "CampBench_S", Vector3(16.9, _h.BASE_Y, -176.4), 6.0)
	_h._add_barrel(g, "CampBarrel_1", Vector3(18.5, _h.BASE_Y, -169.8), 1.0, 12.0)
	_h._add_barrel(g, "CampBarrel_2", Vector3(19.4, _h.BASE_Y, -170.3), 0.92, -25.0)
	_h._mats.add_solid_prop_box(g, "CampCrates_1", Vector3(17.9, _h.BASE_Y + 0.34, -171.2), Vector3(0.76, 0.68, 0.76), Vector3(0.0, 18.0, 0.0), "market_fruit_crates", 1.2, Color.WHITE, _h.LAYER_SOLID, true)
	_h._record_audit("camp_crates_1", "prop", Vector3(17.9, _h.BASE_Y, -171.2), Vector3(0.76, 0.68, 0.76), _h.BASE_Y, g)

	# West Wayfarer Rest: roadside timber shelter, notice board, hay bales, hand-cart
	_build_wayfarer_shelter(g, Vector3(-18.5, _h.BASE_Y, -169.5), 18.0)
	_build_notice_board(g, Vector3(-13.5, _h.BASE_Y, -165.5), 25.0)
	_add_hay_bale(g, "WestHayBale_1", Vector3(-22.2, _h.BASE_Y, -173.4), 14.0)
	_add_hay_bale(g, "WestHayBale_2", Vector3(-21.1, _h.BASE_Y, -174.2), -22.0)
	_build_hand_cart(g, Vector3(-15.5, _h.BASE_Y, -175.6), -36.0)

	# Asymmetric North Outskirts foreground dressing breaking cam04 mirror balance (clear of Guard/Scout/Merchant)
	_add_hay_bale(g, "WestFgHayBale_1", Vector3(-10.8, _h.BASE_Y, -158.6), 28.0)
	_add_hay_bale(g, "WestFgHayBale_2", Vector3(-11.9, _h.BASE_Y, -159.5), -14.0)
	_h._add_barrel(g, "WestFgBarrel_1", Vector3(-9.5, _h.BASE_Y, -157.8), 1.04, -18.0)
	_h._add_wilderness_stone_cairn(g, "WestFgTrailBoulder", Vector3(-8.2, _h.BASE_Y, -161.4), 1.16, 48.0, false)
	_h._mats.add_solid_prop_box(g, "EastFgCargoCrate_1", Vector3(11.4, _h.BASE_Y + 0.34, -159.2), Vector3(0.84, 0.68, 0.80), Vector3(0.0, 24.0, 0.0), "market_fruit_crates", 1.2, Color.WHITE, _h.LAYER_SOLID, true).visibility_range_end = 86.0
	_h._mats.add_solid_prop_box(g, "EastFgCargoCrate_2", Vector3(12.2, _h.BASE_Y + 0.26, -158.4), Vector3(0.60, 0.52, 0.60), Vector3(0.0, -16.0, 0.0), "wood_oak_furniture", 1.2, Color(0.95, 0.88, 0.78), _h.LAYER_SOLID, true).visibility_range_end = 86.0
	_h._build_log_bench(g, "EastFgWaysideBench", Vector3(9.6, _h.BASE_Y, -162.8), -32.0)
	_h._add_wilderness_stone_cairn(g, "EastFgMossCairn", Vector3(14.8, _h.BASE_Y, -161.0), 1.22, -40.0, true)


func _build_merchant_wagon(parent: Node3D, pos: Vector3, yaw_deg: float) -> void:
	var w: Node3D = Node3D.new()
	w.name = "CaravanMerchantWagon"
	w.position = pos
	w.rotation_degrees.y = yaw_deg
	parent.add_child(w)

	# 4 Spoked Oak Wheels grounded cleanly at local y = 0 (center y = 0.56)
	for wx: float in [-1.14, 1.14]:
		for wz: float in [-1.15, 1.15]:
			var wh_holder: Node3D = Node3D.new()
			wh_holder.name = "Wheel_%d_%d" % [int(wx * 10.0), int(wz * 10.0)]
			wh_holder.position = Vector3(wx, 0.56, wz)
			wh_holder.rotation_degrees.z = 90.0
			w.add_child(wh_holder)
			_h._mats.add_solid_cylinder(wh_holder, "Rim", Vector3(0.0, -0.09, 0.0), 0.56, 0.18, "timber_beam_dark", 12, 1.4, Color.WHITE, _h.LAYER_SOLID, true)
			_h._mats.add_solid_cylinder(wh_holder, "Hub", Vector3(0.0, -0.13, 0.0), 0.18, 0.26, "wood_oak_furniture", 8, 1.0, Color(0.95, 0.85, 0.70), _h.LAYER_SOLID, true)

	# Axles, undercarriage cargo crate, timber wagon bed, slatted side rails & driver seat
	_h._mats.add_solid_prop_box(w, "WagonAxleF", Vector3(0.0, 0.56,  1.15), Vector3(2.26, 0.16, 0.18), Vector3.ZERO, "timber_beam_dark", 1.8, Color.WHITE, _h.LAYER_SOLID, true)
	_h._mats.add_solid_prop_box(w, "WagonAxleB", Vector3(0.0, 0.56, -1.15), Vector3(2.26, 0.16, 0.18), Vector3.ZERO, "timber_beam_dark", 1.8, Color.WHITE, _h.LAYER_SOLID, true)
	_h._mats.add_solid_prop_box(w, "WagonUndercarriageCrate", Vector3(0.0, 0.30, 0.0), Vector3(1.10, 0.60, 1.50), Vector3.ZERO, "market_fruit_crates", 1.4, Color(0.92, 0.86, 0.78), _h.LAYER_SOLID, true)
	_h._mats.add_solid_prop_box(w, "WagonBed", Vector3(0.0, 0.76, 0.0), Vector3(2.08, 0.22, 3.60), Vector3.ZERO, "wood_planks_oak", 2.2, Color(0.90, 0.78, 0.62), _h.LAYER_SOLID, true)
	for sx: float in [-0.98, 0.98]:
		_h._mats.add_solid_prop_box(w, "WagonSideRail_%.0f" % sx, Vector3(sx, 1.24, -0.10), Vector3(0.12, 0.72, 3.20), Vector3.ZERO, "wood_oak_furniture", 2.0, Color.WHITE, _h.LAYER_SOLID, true)
	_h._mats.add_solid_prop_box(w, "WagonSeat", Vector3(0.0, 1.12, 1.48), Vector3(1.88, 0.22, 0.52), Vector3.ZERO, "wood_oak_furniture", 1.8, Color.WHITE, _h.LAYER_SOLID, true)

	# Curved canvas wagon hood (segmented arch canopy + cargo sacks)
	var arch_segs: int = 6
	for ai in range(arch_segs):
		var t: float = (float(ai) + 0.5) / float(arch_segs)
		var ang: float = lerpf(-0.42 * PI, 0.42 * PI, t)
		var hx: float = sin(ang) * 1.06
		var hy: float = 1.62 + cos(ang) * 1.12
		var roll: float = -rad_to_deg(ang)
		_h._mats.add_solid_prop_box(
			w, "WagonCanopy_%d" % ai, Vector3(hx, hy, -0.25), Vector3(0.56, 0.12, 2.86),
			Vector3(0.0, 0.0, roll), "sail_cloth_cream", 2.0, Color(1.02, 0.98, 0.90), _h.LAYER_SOLID, true
		)
	_h._mats.add_solid_prop_box(w, "WagonCargoCrate", Vector3(-0.32, 1.18, -0.45), Vector3(0.76, 0.60, 0.84), Vector3.ZERO, "market_fruit_crates", 1.2, Color.WHITE, _h.LAYER_SOLID, true)
	_h._mats.add_solid_prop_box(w, "WagonCargoSack", Vector3(0.42, 1.12, -0.25), Vector3(0.62, 0.48, 0.72), Vector3(0.0, 15.0, 0.0), "sail_cloth_cream", 1.2, Color(0.95, 0.90, 0.80), _h.LAYER_SOLID, true)

	var wl: OmniLight3D = OmniLight3D.new()
	wl.name = "WagonLanternLight"
	wl.position = Vector3(0.0, 2.35, 1.60)
	wl.light_color = Color("#FFCA7A")
	wl.light_energy = 1.35
	wl.omni_range = 10.5
	wl.shadow_enabled = false
	w.add_child(wl)
	_h._register_light(wl, true, 0.06, 0.7)
	var c_wl: int = w.get_child_count()
	_Props3D.add_3d_lantern(w, _h._mats, "WagonFrontLantern", Vector3(0.0, 2.05, 1.56), 0.36, 0.44, 1.4, true)
	for ci in range(c_wl, w.get_child_count()):
		_h._rename_child_meshes_prefix(w.get_child(ci), "Lantern_")

	_h._record_audit("caravan_merchant_wagon", "prop", pos, Vector3(2.4, 2.8, 3.8), pos.y, w)


func _build_campfire_ring(parent: Node3D, pos: Vector3) -> void:
	var cf: Node3D = Node3D.new()
	cf.name = "CaravanCampfire"
	cf.position = pos
	parent.add_child(cf)

	for si in range(8):
		var a: float = float(si) * TAU / 8.0
		var sp: Vector3 = Vector3(cos(a) * 0.74, 0.14, sin(a) * 0.74)
		_h._mats.add_solid_prop_box(cf, "StoneRing_%d" % si, sp, Vector3(0.36, 0.32, 0.34), Vector3(0.0, -rad_to_deg(a), 0.0), "curb_stone", 1.4, Color(0.78, 0.76, 0.74), _h.LAYER_SOLID, true)
	var log_ys: Array[float] = [0.15, 0.21, 0.27]
	for li in range(3):
		var la: float = float(li) * 60.0 + 18.0
		_h._mats.add_solid_prop_box(cf, "CharredLog_%d" % li, Vector3(0.0, log_ys[li], 0.0), Vector3(0.96, 0.18, 0.18), Vector3(8.0, la, 0.0), "timber_beam_dark", 1.2, Color(0.55, 0.42, 0.34), _h.LAYER_SOLID, true)

	var ember_mat: ShaderMaterial = _h._mats.get_world_mat("hearth_brick_stone", Vector2.ONE, Color(1.45, 0.62, 0.18), false, false, 1.85, Color(1.0, 0.46, 0.12))
	var flame_mat: ShaderMaterial = _h._mats.get_world_mat("plaster_warm_ochre", Vector2.ONE, Color(1.55, 1.05, 0.32), false, false, 2.60, Color(1.0, 0.66, 0.18))
	var ember: MeshInstance3D = MeshInstance3D.new()
	ember.name = "CampfireEmbers"
	ember.mesh = _h._mats._build_uv_box_mesh(Vector3(0.52, 0.18, 0.52), 0.6, 0.6, ember_mat)
	ember.position = Vector3(0.0, 0.12, 0.0)
	ember.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cf.add_child(ember)
	_h._mats.mark_no_batch(ember)

	for fi in range(3):
		var fmi: MeshInstance3D = MeshInstance3D.new()
		fmi.name = "CampfireFlame_%d" % fi
		fmi.mesh = _h._mats._build_uv_box_mesh(Vector3(0.22, 0.38, 0.22), 0.5, 0.5, flame_mat)
		var bpos: Vector3 = Vector3((float(fi) - 1.0) * 0.14, 0.38, (0.10 if fi == 1 else -0.06))
		fmi.position = bpos
		fmi.rotation_degrees = Vector3(12.0 * float(fi - 1), float(fi) * 42.0, 0.0)
		fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cf.add_child(fmi)
		_h._mats.mark_no_batch(fmi)
		_h._flame_plumes.append({"node": fmi, "base_pos": bpos, "phase": float(fi) * 1.9})

	var fl: OmniLight3D = OmniLight3D.new()
	fl.name = "CampfireLight"
	fl.position = Vector3(0.0, 0.95, 0.0)
	fl.light_color = Color("#FFA850")
	fl.light_energy = 1.90
	fl.omni_range = 11.5
	fl.omni_attenuation = 1.20
	fl.shadow_enabled = false
	cf.add_child(fl)
	_h._register_light(fl, true, 0.16, 0.3)
	_h._record_audit("caravan_campfire", "prop", pos, Vector3(1.6, 0.5, 1.6), pos.y, cf)


func _build_wayfarer_shelter(parent: Node3D, pos: Vector3, yaw_deg: float) -> void:
	var s: Node3D = Node3D.new()
	s.name = "WayfarerRoadsideShelter"
	s.position = pos
	s.rotation_degrees.y = yaw_deg
	parent.add_child(s)

	for px: float in [-1.85, 1.85]:
		for pz: float in [-1.45, 1.45]:
			_h._mats.add_solid_prop_box(s, "PostPlinth_%.1f_%.1f" % [px, pz], Vector3(px, 0.16, pz), Vector3(0.42, 0.36, 0.42), Vector3.ZERO, "curb_stone", 1.4, Color.WHITE, _h.LAYER_SOLID, true)
			_h._mats.add_solid_prop_box(s, "Post_%.1f_%.1f" % [px, pz], Vector3(px, 1.48, pz), Vector3(0.24, 2.36, 0.24), Vector3.ZERO, "timber_beam_dark", 1.8, Color.WHITE, _h.LAYER_SOLID, true)
	_h._mats.add_sloped_roof(s, "ShelterRoof", Vector3(0.0, 2.66, 0.0), 4.40, 3.60, 1.15, 0.0, "roof_terracotta", 2.4, Color(1.0, 0.95, 0.90), true, false, "plaster_timber_cream", true)
	_h._mats.add_solid_prop_box(s, "ShelterBench", Vector3(0.0, 0.32, -0.82), Vector3(2.40, 0.64, 0.60), Vector3.ZERO, "wood_oak_furniture", 1.8, Color.WHITE, _h.LAYER_SOLID, true)

	var sl: OmniLight3D = OmniLight3D.new()
	sl.name = "ShelterLanternLight"
	sl.position = Vector3(0.0, 2.35, 1.35)
	sl.light_color = Color("#FFD288")
	sl.light_energy = 1.40
	sl.omni_range = 11.0
	sl.shadow_enabled = false
	s.add_child(sl)
	_h._register_light(sl, true, 0.07, 1.4)
	var c_l: int = s.get_child_count()
	_Props3D.add_3d_lantern(s, _h._mats, "ShelterLantern", Vector3(0.0, 2.02, 1.35), 0.38, 0.46, 1.45, true)
	for ci in range(c_l, s.get_child_count()):
		_h._rename_child_meshes_prefix(s.get_child(ci), "Lantern_")
	var bench_world: Vector3 = pos + (Basis(Vector3.UP, deg_to_rad(yaw_deg)) * Vector3(0.0, 0.0, -0.82))
	_h._record_audit("wayfarer_shelter", "prop", bench_world, Vector3(2.40, 0.64, 0.60), pos.y, s)


func _build_notice_board(parent: Node3D, pos: Vector3, yaw_deg: float) -> void:
	var nb: Node3D = Node3D.new()
	nb.name = "OutskirtsNoticeBoard"
	nb.position = pos
	nb.rotation_degrees.y = yaw_deg
	parent.add_child(nb)
	_h._mats.add_solid_prop_box(nb, "BoardPlinth", Vector3(0.0, 0.28, 0.0), Vector3(2.20, 0.52, 0.42), Vector3.ZERO, "curb_stone", 1.8, Color(0.92, 0.90, 0.86), _h.LAYER_SOLID, true)
	for sx: float in [-0.95, 0.95]:
		_h._mats.add_solid_prop_box(nb, "BoardPost_%.1f" % sx, Vector3(sx, 1.15, 0.0), Vector3(0.20, 2.36, 0.20), Vector3.ZERO, "timber_beam_dark", 1.6, Color.WHITE, _h.LAYER_SOLID, true)
	_h._mats.add_solid_prop_box(nb, "BoardBacking", Vector3(0.0, 1.45, 0.0), Vector3(1.86, 1.26, 0.16), Vector3.ZERO, "bounty_board_parchment", 1.8, Color.WHITE, _h.LAYER_SOLID, true)
	_h._mats.add_sloped_roof(nb, "BoardCanopy", Vector3(0.0, 2.28, 0.0), 2.30, 0.68, 0.36, 0.0, "roof_terracotta", 1.6, Color.WHITE, true, false, "timber_beam_dark", true)
	_h._record_audit("outskirts_notice_board", "prop", pos, Vector3(2.2, 2.4, 0.5), pos.y, nb)


func _add_hay_bale(parent: Node3D, hname: String, pos: Vector3, yaw_deg: float) -> void:
	var hb: Node3D = Node3D.new()
	hb.name = hname
	hb.position = pos
	hb.rotation_degrees.y = yaw_deg
	parent.add_child(hb)
	var roll: Node3D = Node3D.new()
	roll.name = "RollAxis"
	roll.position = Vector3(0.0, 0.44, 0.0)
	roll.rotation_degrees.z = 90.0
	hb.add_child(roll)
	_h._mats.add_solid_cylinder(
		roll, "StrawRoll", Vector3(0.0, -0.58, 0.0), 0.44, 1.16,
		"grass_terrace_wheat", 10, 1.4, Color(0.92, 0.78, 0.36), _h.LAYER_SOLID, true
	)
	for tx: float in [-0.34, 0.34]:
		_h._mats.add_solid_cylinder(
			roll, "TwineBand_%.0f" % absf(tx * 100.0), Vector3(0.0, tx - 0.03, 0.0), 0.455, 0.06,
			"timber_beam_dark", 10, 1.2, Color(0.42, 0.34, 0.24), 0, true
		)
	_h._record_audit(hname.to_lower(), "prop", pos, Vector3(1.16, 0.88, 0.88), pos.y, hb)


func _build_hand_cart(parent: Node3D, pos: Vector3, yaw_deg: float) -> void:
	var c: Node3D = Node3D.new()
	c.name = "WayfarerHandCart"
	c.position = pos
	c.rotation_degrees.y = yaw_deg
	parent.add_child(c)
	for wx: float in [-0.78, 0.78]:
		var wh: Node3D = Node3D.new()
		wh.name = "Wheel_%.0f" % wx
		wh.position = Vector3(wx, 0.46, 0.0)
		wh.rotation_degrees.z = 90.0
		c.add_child(wh)
		_h._mats.add_solid_cylinder(wh, "Rim", Vector3(0.0, -0.07, 0.0), 0.46, 0.14, "timber_beam_dark", 10, 1.2, Color.WHITE, _h.LAYER_SOLID, true)
	_h._mats.add_solid_prop_box(c, "CartBed", Vector3(0.0, 0.56, 0.0), Vector3(1.36, 0.42, 1.85), Vector3.ZERO, "wood_planks_oak", 1.6, Color.WHITE, _h.LAYER_SOLID, true)
	_h._mats.add_solid_prop_box(c, "CartSack", Vector3(0.0, 0.90, -0.15), Vector3(0.84, 0.42, 0.96), Vector3.ZERO, "sail_cloth_cream", 1.2, Color(0.95, 0.89, 0.78), _h.LAYER_SOLID, true)
	_h._record_audit("wayfarer_hand_cart", "prop", pos, Vector3(1.7, 1.1, 1.9), pos.y, c)


# ---------------------------------------------------------------------------
# C2. Zone 2 — West Golden Wheat Terraces & Countryside Windmill
# ---------------------------------------------------------------------------


func _build_zone2_wheat_terraces_and_mill() -> void:
	var g: Node3D = _h._make_group("Zone2_WheatTerracesAndMill")

	# Smooth earthen-stone ramp 0->1 (x = -27.5..-37.0, z = -203..-197, Y = 9.0 -> 10.8m)
	_h._add_sloped_x_slab(
		g, "WheatRamp01_Ramp",
		-37.00, -27.50, -203.00, -197.00, _h.WHEAT_T1_Y, _h.BASE_Y, 8.20, 8.20,
		"dirt_path_moss", 3.4, Color(0.98, 0.94, 0.86), _h.LAYER_WALKABLE
	)
	for rz: float in [-203.16, -196.84]:
		_h._add_sloped_x_slab(
			g, "WheatRamp01_Curb_%.0f" % rz,
			-37.00, -27.50, rz - 0.14, rz + 0.14, _h.WHEAT_T1_Y + 0.34, _h.BASE_Y + 0.34, _h.BASE_Y - 0.10, _h.BASE_Y - 0.10,
			"curb_stone", 2.4, Color.WHITE, _h.LAYER_SOLID | _h.LAYER_GUARDRAIL
		)

	# Smooth earthen-stone ramp 1->2 (x = -42.5..-51.0, z = -232.5..-226.5, Y = 10.8 -> 12.2m)
	_h._add_sloped_x_slab(
		g, "WheatRamp12_Ramp",
		-51.00, -42.50, -232.50, -226.50, _h.WHEAT_T2_Y, _h.WHEAT_T1_Y, 9.80, 9.80,
		"dirt_path_moss", 3.4, Color(0.98, 0.94, 0.86), _h.LAYER_WALKABLE
	)
	for rz2: float in [-232.66, -226.34]:
		_h._add_sloped_x_slab(
			g, "WheatRamp12_Curb_%.0f" % rz2,
			-51.00, -42.50, rz2 - 0.14, rz2 + 0.14, _h.WHEAT_T2_Y + 0.34, _h.WHEAT_T1_Y + 0.34, _h.WHEAT_T1_Y - 0.10, _h.WHEAT_T1_Y - 0.10,
			"curb_stone", 2.4, Color.WHITE, _h.LAYER_SOLID | _h.LAYER_GUARDRAIL
		)

	# Stone retaining masonry trim & split-rail fences along terrace drop-offs (clear of ramps!)
	_h._add_retaining_parapet_x(g, "T1Wall_EastS", -37.00, -196.64, -184.00, _h.BASE_Y, _h.WHEAT_T1_Y)
	_h._add_retaining_parapet_x(g, "T1Wall_EastN", -37.00, -248.00, -203.36, _h.BASE_Y, _h.WHEAT_T1_Y)
	_h._add_retaining_parapet_z(g, "T1Wall_South", -86.00, -37.65, -184.00, _h.BASE_Y, _h.WHEAT_T1_Y)
	_h._add_retaining_parapet_x(g, "T2Wall_EastS", -51.00, -226.14, -216.00, _h.WHEAT_T1_Y, _h.WHEAT_T2_Y)
	_h._add_retaining_parapet_x(g, "T2Wall_EastN", -51.00, -248.00, -232.86, _h.WHEAT_T1_Y, _h.WHEAT_T2_Y)
	_h._add_retaining_parapet_z(g, "T2Wall_South", -86.00, -51.65, -216.00, _h.WHEAT_T1_Y, _h.WHEAT_T2_Y)
	# Frame NW Meadow Ridge cleanly behind Tier 1/2 wheat (0 bare dark greybox plateau!)
	_h._add_retaining_parapet_z(g, "NWRidgeWall_W", -85.20, -51.65, -248.00, _h.WHEAT_T2_Y, 12.60)
	_h._add_retaining_parapet_z(g, "NWRidgeWall_E", -50.65, -34.26, -248.00, _h.WHEAT_T1_Y, 12.60)
	_h._add_split_rail_fence(g, "NWRidgeEastFence", Vector3(-34.26, 12.60, -289.20), Vector3(-34.26, 12.60, -248.20))
	for nwb: Array in [
		[-79.0, 12.42, -256.0, Vector3(1.3, 1.2, 1.3), 24.0, true],
		[-64.0, 12.48, -263.5, Vector3(1.5, 1.4, 1.4), -38.0, false],
		[-48.5, 12.44, -255.0, Vector3(1.2, 1.1, 1.2), 52.0, true],
		[-41.0, 12.50, -271.0, Vector3(1.4, 1.3, 1.3), -16.0, false],
	]:
		_h._add_outskirts_boulder(
			g, "NWRidgeBoulder_%.0f" % absf(float(nwb[0])),
			Vector3(float(nwb[0]), float(nwb[1]), float(nwb[2])),
			nwb[3] as Vector3, float(nwb[4]), bool(nwb[5]), 12.7, 12.60
		)

	# Rustic oak fences framing wheat fields (clear of slime_west_1..3 & slime_terrace_1)
	_h._add_split_rail_fence(g, "WheatFence_SouthVerge", Vector3(-44.0, _h.BASE_Y, -163.5), Vector3(-76.0, _h.BASE_Y, -163.5))
	_h._add_split_rail_fence(g, "WheatFence_T1_East", Vector3(-39.2, _h.WHEAT_T1_Y, -186.5), Vector3(-39.2, _h.WHEAT_T1_Y, -194.5))
	_h._add_split_rail_fence(g, "WheatFence_T1_Mill", Vector3(-69.5, _h.WHEAT_T1_Y, -212.5), Vector3(-56.0, _h.WHEAT_T1_Y, -212.5))

	# Countryside Stone Windmill Barn (`OutskirtsFarmMill`) at (-58, 10.8, -208)
	_build_countryside_windmill(g, Vector3(-58.0, _h.WHEAT_T1_Y, -208.0), 38.0)

	# Hay bales & flour sacks near Windmill
	_add_hay_bale(g, "MillHayBale_1", Vector3(-61.5, _h.WHEAT_T1_Y, -202.2), 24.0)
	_add_hay_bale(g, "MillHayBale_2", Vector3(-62.8, _h.WHEAT_T1_Y, -203.0), -18.0)
	_h._add_barrel(g, "MillBarrel_1", Vector3(-54.6, _h.WHEAT_T1_Y, -205.2), 1.0, 20.0)


func _build_countryside_windmill(parent: Node3D, pos: Vector3, yaw_deg: float) -> void:
	var m: Node3D = Node3D.new()
	m.name = "OutskirtsFarmMill"
	m.position = pos
	m.rotation_degrees.y = yaw_deg
	parent.add_child(m)

	# Stone plinth, lower stone mill barn, upper plaster loft, terracotta roof & chimney
	_h._mats.add_solid_prop_box(m, "MillPlinth", Vector3(0.0, 0.18, 0.0), Vector3(5.60, 0.44, 5.60), Vector3.ZERO, "curb_stone", 2.8, Color.WHITE, _h.LAYER_SOLID, true)
	_h._mats.add_solid_prop_box(m, "MillStoneBase", Vector3(0.0, 2.30, 0.0), Vector3(4.90, 3.80, 4.90), Vector3.ZERO, "stone_foundation", 3.2, Color.WHITE, _h.LAYER_SOLID, true)
	_h._mats.add_solid_prop_box(m, "MillUpperLoft", Vector3(0.0, 5.95, 0.0), Vector3(4.30, 3.50, 4.30), Vector3.ZERO, "plaster_timber_cream", 3.2, Color.WHITE, _h.LAYER_SOLID, true)
	_h._mats.add_sloped_roof(m, "MillRoof", Vector3(0.0, 7.72, 0.0), 5.10, 5.10, 2.15, 0.0, "roof_terracotta", 2.6, Color(1.0, 0.94, 0.88), true, false, "plaster_timber_cream", true)
	_h._mats.add_solid_prop_box(m, "MillChimney", Vector3(-1.55, 8.60, -1.25), Vector3(0.76, 2.20, 0.76), Vector3.ZERO, "hearth_brick_stone", 2.0, Color.WHITE, _h.LAYER_SOLID, true)

	# Timber porch & 3D static barn door (ZERO flat door_oak_arched!)
	_h._mats.add_solid_prop_box(m, "MillPorchDeck", Vector3(0.0, 0.10, 3.05), Vector3(2.80, 0.24, 1.35), Vector3.ZERO, "wood_planks_oak", 1.8, Color.WHITE, _h.LAYER_WALKABLE, true)
	for px: float in [-1.20, 1.20]:
		_h._mats.add_solid_prop_box(m, "MillPorchPost_%.1f" % px, Vector3(px, 1.48, 3.55), Vector3(0.20, 2.52, 0.20), Vector3.ZERO, "timber_beam_dark", 1.6, Color.WHITE, _h.LAYER_SOLID, true)
	_h._mats.add_sloped_roof(m, "MillPorchRoof", Vector3(0.0, 2.75, 3.12), 3.10, 1.48, 0.64, 0.0, "roof_terracotta", 2.0, Color.WHITE, true, false, "timber_beam_dark", true)
	_Kit30.build_3d_static_door(m, _h._mats, "MillBarn3DDoor", Vector3(0.0, 0.22, 2.46), 1.86, 2.48, 0.0, "cottage", true)

	# Warm leaded windows & lantern
	for wz_y: float in [2.35, 5.85]:
		var wz: float = 2.50 if wz_y < 4.0 else 2.20
		_h._mats.add_solid_prop_box(m, "MillWinE_%.1f" % wz_y, Vector3(wz, wz_y, 0.0), Vector3(0.16, 1.25, 1.05), Vector3.ZERO, "window_warm_leaded", 1.4, Color(1.06, 0.98, 0.86), _h.LAYER_SOLID, true)
		_h._mats.add_solid_prop_box(m, "MillWinW_%.1f" % wz_y, Vector3(-wz, wz_y, 0.0), Vector3(0.16, 1.25, 1.05), Vector3.ZERO, "window_warm_leaded", 1.4, Color(1.06, 0.98, 0.86), _h.LAYER_SOLID, true)

	var ml: OmniLight3D = OmniLight3D.new()
	ml.name = "MillPorchLight"
	ml.position = Vector3(0.0, 2.45, 3.65)
	ml.light_color = Color("#FFD288")
	ml.light_energy = 1.55
	ml.omni_range = 12.0
	ml.shadow_enabled = false
	m.add_child(ml)
	_h._register_light(ml, true, 0.08, 1.2)
	var c_l: int = m.get_child_count()
	_Props3D.add_3d_lantern(m, _h._mats, "MillPorchLantern", Vector3(1.20, 2.25, 3.74), 0.42, 0.50, 1.45, true)
	for ci in range(c_l, m.get_child_count()):
		_h._rename_child_meshes_prefix(m.get_child(ci), "Lantern_")

	# Rotating 4-sail oak-and-canvas windmill blades (hub raised +1.1m to y = 7.45m, tip radius 3.42m -> >= 0.64m clear above porch roof!)
	_h._farm_windmill_rotor = Node3D.new()
	_h._farm_windmill_rotor.name = "FarmWindmillRotor"
	_h._farm_windmill_rotor.position = Vector3(0.0, 7.45, 2.65)
	_h._farm_windmill_rotor.rotation_degrees.z = 24.0
	_h._farm_windmill_rotor.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	m.add_child(_h._farm_windmill_rotor)
	_h._mats.mark_no_batch(_h._farm_windmill_rotor)

	var hub_mi: MeshInstance3D = MeshInstance3D.new()
	hub_mi.name = "MillHub"
	hub_mi.mesh = _h._mats.make_box_mesh(Vector3(0.58, 0.58, 0.96), "timber_beam_dark", 1.4, Color.WHITE)
	_h._farm_windmill_rotor.add_child(hub_mi)

	for bi in range(4):
		var blade: Node3D = Node3D.new()
		blade.name = "MillBlade_%d" % bi
		blade.rotation_degrees.z = float(bi) * 90.0
		_h._farm_windmill_rotor.add_child(blade)

		var spar: MeshInstance3D = MeshInstance3D.new()
		spar.name = "BladeSpar"
		spar.mesh = _h._mats.make_box_mesh(Vector3(0.18, 3.20, 0.18), "timber_beam_dark", 2.0, Color.WHITE)
		spar.position = Vector3(0.0, 1.82, 0.16)
		blade.add_child(spar)

		var sail: MeshInstance3D = MeshInstance3D.new()
		sail.name = "BladeSail"
		sail.mesh = _h._mats.make_box_mesh(Vector3(0.94, 2.55, 0.05), "sail_cloth_cream", 2.0, Color(1.04, 1.00, 0.92))
		sail.material_override = _h._mats.get_world_mat("sail_cloth_cream", Vector2.ONE, Color(1.04, 1.00, 0.92), false, true)
		sail.position = Vector3(0.40, 2.02, 0.24)
		sail.rotation_degrees.y = 8.0
		blade.add_child(sail)

	_h._record_audit("outskirts_farm_mill", "landmark", pos, Vector3(5.6, 8.8, 6.2), pos.y, m)


# ---------------------------------------------------------------------------
# C3. Zone 3 — East Birch-Pine Brook Woods, Timber Bridge & Vista Overlook
# ---------------------------------------------------------------------------


func _build_zone3_brook_woods_and_vista() -> void:
	var g: Node3D = _h._make_group("Zone3_BrookWoodsAndVista")

	# 1. Flowing Emerald Brook Water Sheet (Y = 7.90m, z = -245.5 -> -153.6) + Spring & Coastal Waterfalls
	_build_brook_water_and_waterfalls(g)

	# 2. Brook bank safety boulders & mossy curbs + two walkable ford ramps (0 stuck!)
	_build_brook_banks_and_fords(g)

	# 3. Walkable Arched Timber Footbridge at (+52.0, 9.0, -196.0)
	_build_brook_timber_arch_bridge(g)

	# 4. Southern Cliff Panorama Overlook (`WindbellVistaOverlook`) at (+58.0, 10.6, -158.0)
	_build_vista_overlook_deck(g)


func _build_brook_water_and_waterfalls(parent: Node3D) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps: int = 18
	var z_start: float = -245.5
	var z_end: float = -153.6
	for i in range(steps):
		var z0: float = lerpf(z_start, z_end, float(i) / float(steps))
		var z1: float = lerpf(z_start, z_end, float(i + 1) / float(steps))
		var cx0: float = _h._brook_cx(z0)
		var cx1: float = _h._brook_cx(z1)
		var hw: float = 2.34
		var p00: Vector3 = Vector3(cx0 - hw, _h.BROOK_WATER_Y, z0)
		var p10: Vector3 = Vector3(cx0 + hw, _h.BROOK_WATER_Y, z0)
		var p01: Vector3 = Vector3(cx1 - hw, _h.BROOK_WATER_Y, z1)
		var p11: Vector3 = Vector3(cx1 + hw, _h.BROOK_WATER_Y, z1)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(0.0, float(i) * 0.5)); st.add_vertex(p00)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(1.0, float(i) * 0.5)); st.add_vertex(p10)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(1.0, float(i + 1) * 0.5)); st.add_vertex(p11)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(0.0, float(i) * 0.5)); st.add_vertex(p00)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(1.0, float(i + 1) * 0.5)); st.add_vertex(p11)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(0.0, float(i + 1) * 0.5)); st.add_vertex(p01)
	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	var wmat: ShaderMaterial = _h._mats.get_emerald_water_mat(false, Vector2(0.0, 1.0), 18.0, 0.08, 0.94)
	_h._water_mats.append(wmat)
	var bmi: MeshInstance3D = MeshInstance3D.new()
	bmi.name = "OutskirtsBrookWater"
	bmi.mesh = mesh
	bmi.material_override = wmat
	bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(bmi)
	_h._mats.mark_no_batch(bmi)

	# Northern Spring Waterfall Rock at (+52.0, 11.6, -246.0) — separated & staggered Y (0 ZF2, COL2/SF safe)
	_h._add_outskirts_boulder(parent, "SpringRock_W", Vector3(47.6, 8.80, -245.8), Vector3(1.5, 2.2, 1.5), 18.0, true, 10.0, _h.BASE_Y)
	_h._add_outskirts_boulder(parent, "SpringRock_E", Vector3(56.6, 8.92, -245.8), Vector3(1.6, 2.3, 1.5), -24.0, true, 10.0, _h.BASE_Y)
	_h._add_outskirts_boulder(parent, "SpringRock_Back", Vector3(52.0, 11.2, -247.8), Vector3(1.8, 1.8, 1.6), 45.0, true, 10.5, 11.6)
	var wf_sp_mat: ShaderMaterial = _h._mats.get_waterfall_mat(1.50)
	_h._water_mats.append(wf_sp_mat)
	_h._mats.add_r27_glb_instance(parent, "BrookSpringWaterfallSheet", "curved_waterfall_sheet.glb", Vector3(52.0, 11.5, -246.0), Vector3(0.75, 0.34, 0.65), 0.0, {"_all": wf_sp_mat}, false, false)

	# Southern Coastal Waterfall Drop into sea at (+50.0, -0.7, -153.5)
	_h._mats.add_solid_prop_box(parent, "BrookCoastalCliffBack", Vector3(50.0, 3.575, -153.10), Vector3(4.52, 7.85, 0.72), Vector3.ZERO, "water_stone_moss", 3.2, Color(0.54, 0.62, 0.60), _h.LAYER_SOLID, true)
	var wf_coast_mat: ShaderMaterial = _h._mats.get_waterfall_mat(1.65)
	_h._water_mats.append(wf_coast_mat)
	_h._mats.add_r27_glb_instance(parent, "BrookCoastalWaterfallSheet", "curved_waterfall_sheet.glb", Vector3(50.0, _h.BROOK_WATER_Y, -153.4), Vector3(0.84, 0.72, 0.80), 0.0, {"_all": wf_coast_mat}, false, false)
	# Coastal parapet weir + bank piers (Z = -154.05, strictly clear of 52.30 bank seam)
	_h._mats.add_solid_prop_box(parent, "BrookCoastalWeirPier_W", Vector3(47.30, 8.63, -154.05), Vector3(0.54, 2.30, 0.54), Vector3.ZERO, "stone_foundation", 2.2, Color(0.88, 0.88, 0.84), _h.LAYER_SOLID | _h.LAYER_GUARDRAIL, true)
	_h._mats.add_solid_prop_box(parent, "BrookCoastalWeirPier_E", Vector3(52.72, 8.63, -154.05), Vector3(0.54, 2.30, 0.54), Vector3.ZERO, "stone_foundation", 2.2, Color(0.88, 0.88, 0.84), _h.LAYER_SOLID | _h.LAYER_GUARDRAIL, true)
	_h._mats.add_solid_prop_box(parent, "BrookCoastalWeirRail", Vector3(50.0, 9.52, -154.05), Vector3(4.60, 1.12, 0.40), Vector3.ZERO, "curb_stone", 2.4, Color(0.92, 0.90, 0.86), _h.LAYER_SOLID | _h.LAYER_GUARDRAIL, true)


func _build_brook_banks_and_fords(parent: Node3D) -> void:
	# Intermittent mossy bank boulders along west & east brook edges (clear of bridge z=-198..-194 & vista ramp z=-163.5..-158.5)
	var bank_zs: Array[float] = [-170.0, -187.0, -206.0, -217.0, -234.0]
	for bi in range(bank_zs.size()):
		var bz: float = bank_zs[bi]
		var cx: float = _h._brook_cx(bz)
		_h._add_outskirts_boulder(parent, "BrookBankBoulderW_%d" % bi, Vector3(cx - 2.9, _h.BASE_Y - 0.15, bz), Vector3(0.68, 0.62, 0.72), float(bi) * 37.0, false, _h.BASE_Y + 0.2, _h.BASE_Y)
		_h._add_outskirts_boulder(parent, "BrookBankBoulderE_%d" % bi, Vector3(cx + 2.9, _h.BASE_Y - 0.15, bz - 2.0), Vector3(0.72, 0.65, 0.68), float(bi) * 53.0, true, _h.BASE_Y + 0.2, _h.BASE_Y)

	# Walkable mossy stone ford ramps out of the brook channel (prevents ever getting trapped in brook)
	_h._add_sloped_x_slab(parent, "BrookFordRamp_W", 47.50, 50.80, -183.50, -179.50, _h.BASE_Y, _h.BROOK_BED_Y, 7.20, 7.20, "water_stone_moss", 2.8, Color(0.84, 0.90, 0.86), _h.LAYER_WALKABLE)
	_h._add_sloped_x_slab(parent, "BrookFordRamp_E", 53.20, 56.50, -228.50, -224.50, _h.BROOK_BED_Y, _h.BASE_Y, 7.20, 7.20, "water_stone_moss", 2.8, Color(0.84, 0.90, 0.86), _h.LAYER_WALKABLE)
	_h._add_sloped_x_slab(parent, "BrookFordRamp_NW", 46.80, 50.60, -245.50, -239.00, _h.BASE_Y, _h.BROOK_BED_Y, 7.20, 7.20, "water_stone_moss", 2.8, Color(0.84, 0.90, 0.86), _h.LAYER_WALKABLE)
	_h._add_sloped_x_slab(parent, "BrookFordRamp_NE", 53.40, 57.20, -245.50, -239.00, _h.BROOK_BED_Y, _h.BASE_Y, 7.20, 7.20, "water_stone_moss", 2.8, Color(0.84, 0.90, 0.86), _h.LAYER_WALKABLE)


func _build_brook_timber_arch_bridge(parent: Node3D) -> void:
	var g: Node3D = Node3D.new()
	g.name = "OutskirtsBrookTimberBridge"
	parent.add_child(g)

	var x_start: float = 45.00
	var x_end: float = 59.00
	var segs: int = 6
	var half_w: float = 2.10
	var z_c: float = -196.00

	for si in range(segs):
		var x0: float = lerpf(x_start, x_end, float(si) / float(segs))
		var x1: float = lerpf(x_start, x_end, float(si + 1) / float(segs)) - 0.004
		var t0: float = (x0 - x_start) / (x_end - x_start)
		var t1: float = (x1 - x_start) / (x_end - x_start)
		var y0: float = 9.035 + 0.615 * sin(t0 * PI)
		var y1: float = 9.035 + 0.615 * sin(t1 * PI)
		_h._add_sloped_x_slab(
			g, "BrookBridge_Deck_%d" % si,
			x0, x1, z_c - half_w, z_c + half_w, y0, y1, y0 - 0.28, y1 - 0.28,
			"wood_deck_bridge", 2.4, Color(0.98, 0.90, 0.78), _h.LAYER_WALKABLE
		)
		for sz_sgn: float in [-1.0, 1.0]:
			var z0r: float = z_c + sz_sgn * 1.92 - 0.12
			var z1r: float = z_c + sz_sgn * 1.92 + 0.12
			_h._add_sloped_x_slab(
				g, "BrookBridge_Rail_%d_%d" % [si, int(sz_sgn)],
				x0, x1, z0r, z1r, y0 + 1.00, y1 + 1.00, y0 + 0.84, y1 + 0.84,
				"wood_oak_furniture", 2.0, Color.WHITE, _h.LAYER_SOLID | _h.LAYER_GUARDRAIL
			)
			_h._add_sloped_x_slab(
				g, "BrookBridge_Curb_%d_%d" % [si, int(sz_sgn)],
				x0, x1, z0r, z1r, y0 + 0.24, y1 + 0.24, y0, y1,
				"timber_beam_dark", 2.0, Color.WHITE, _h.LAYER_SOLID | _h.LAYER_GUARDRAIL
			)

	# Bridge end posts, stone bank abutments & timber trestle bents grounded to brook bed
	for x_post: float in [45.2, 48.8, 52.0, 55.2, 58.8]:
		var tp: float = (x_post - x_start) / (x_end - x_start)
		var yp: float = 9.035 + 0.615 * sin(tp * PI)
		for sz_p: float in [-1.92, 1.92]:
			_h._mats.add_solid_prop_box(
				g, "BrookBridge_Post_%.0f_%.0f" % [x_post, sz_p],
				Vector3(x_post, yp + 0.56, z_c + sz_p), Vector3(0.30, 1.24, 0.30),
				Vector3.ZERO, "timber_beam_dark", 1.6, Color.WHITE, _h.LAYER_SOLID | _h.LAYER_GUARDRAIL, true
			)
	for x_bent: float in [48.6, 55.4]:
		var yb: float = 9.035 + 0.615 * sin(((x_bent - x_start) / (x_end - x_start)) * PI)
		for sz_b: float in [-1.85, 1.85]:
			_h._mats.add_solid_prop_box(
				g, "BrookBridge_Bent_%.0f_%.0f" % [x_bent, sz_b],
				Vector3(x_bent, (_h.BROOK_BED_Y - 0.12 + yb - 0.30) * 0.5, z_c + sz_b),
				Vector3(0.34, (yb - 0.30) - (_h.BROOK_BED_Y - 0.12), 0.34), Vector3.ZERO,
				"timber_beam_dark", 2.0, Color.WHITE, _h.LAYER_SOLID, true
			)

	_h._add_outskirts_lantern_post(g, "BrookBridgeLamp_W", Vector3(45.2, _h.BASE_Y, z_c + 2.45), 45.0, true, 1.40, 12.0, 0.8)
	var mid_br_brook_y: float = 9.035 + 0.615 * sin(((52.4 - x_start) / (x_end - x_start)) * PI)
	_h._record_audit("bridge_east_brook_timber", "landmark", Vector3(52.4, mid_br_brook_y, z_c), Vector3(14.0, 1.4, 4.2), mid_br_brook_y, g)


func _build_vista_overlook_deck(parent: Node3D) -> void:
	var g: Node3D = Node3D.new()
	g.name = "WindbellVistaOverlook"
	parent.add_child(g)

	# 1. Wide Smooth Ramp-Bridge from (+46.0, 9.0) across the brook up to (+53.8, 10.6)
	_h._add_sloped_x_slab(
		g, "VistaOverlook_Ramp",
		46.00, 53.80, -163.40, -158.60, _h.BASE_Y, _h.VISTA_Y, _h.BASE_Y - 0.34, _h.VISTA_Y - 0.34,
		"wood_deck_bridge", 2.4, Color(0.98, 0.90, 0.78), _h.LAYER_WALKABLE
	)
	for rz: float in [-163.52, -158.48]:
		_h._add_sloped_x_slab(
			g, "VistaOverlook_RampRail_%.0f" % rz,
			46.00, 53.80, rz - 0.12, rz + 0.12, _h.BASE_Y + 0.98, _h.VISTA_Y + 0.98, _h.BASE_Y + 0.82, _h.VISTA_Y + 0.82,
			"wood_oak_furniture", 2.0, Color.WHITE, _h.LAYER_SOLID | _h.LAYER_GUARDRAIL
		)
		_h._add_sloped_x_slab(
			g, "VistaOverlook_RampCurb_%.0f" % rz,
			46.00, 53.80, rz - 0.12, rz + 0.12, _h.BASE_Y + 0.24, _h.VISTA_Y + 0.24, _h.BASE_Y - 0.04, _h.VISTA_Y - 0.04,
			"timber_beam_dark", 2.0, Color.WHITE, _h.LAYER_SOLID | _h.LAYER_GUARDRAIL
		)
	# Supporting stone piers under vista ramp clear of water
	for rx_p: float in [46.6, 53.3]:
		var ry_p: float = lerpf(_h.BASE_Y, _h.VISTA_Y, (rx_p - 46.0) / 7.8)
		_h._mats.add_solid_prop_box(
			g, "VistaRamp_Support_%.0f" % rx_p,
			Vector3(rx_p, (_h.BROOK_BED_Y - 0.2 + ry_p - 0.34) * 0.5, -161.0),
			Vector3(0.68, (ry_p - 0.34) - (_h.BROOK_BED_Y - 0.2), 4.90), Vector3.ZERO,
			"stone_foundation", 2.6, Color.WHITE, _h.LAYER_SOLID, true
		)

	# 2. Cantilevered Oak Viewing Balcony jutting south over the cliff (x = +55.4..+61.4, z = -153.46..-150.20)
	_h._add_grounded_box(g, "VistaBalcony_Deck", 55.40, 61.40, -153.46, -150.20, _h.VISTA_Y - 0.32, _h.VISTA_Y + 0.025, "wood_deck_bridge", 2.4, Color(0.98, 0.90, 0.78), _h.LAYER_WALKABLE)
	for bx: float in [55.9, 58.4, 60.9]:
		_h._mats.add_solid_prop_box(
			g, "VistaBalcony_Strut_%.0f" % bx,
			Vector3(bx, _h.VISTA_Y - 1.35, -152.10), Vector3(0.32, 0.36, 3.60),
			Vector3(38.0, 0.0, 0.0), "timber_beam_dark", 2.0, Color.WHITE, _h.LAYER_SOLID, true
		)

	# Continuous guardrails around all open edges of Overlook & Balcony (perpendicular ends inset 0.28m -> 0 corner overlap!)
	_h._add_split_rail_fence(g, "VistaBal_S", Vector3(55.55, _h.VISTA_Y + 0.025, -150.35), Vector3(61.25, _h.VISTA_Y + 0.025, -150.35))
	_h._add_split_rail_fence(g, "VistaBal_W", Vector3(55.55, _h.VISTA_Y + 0.025, -153.50), Vector3(55.55, _h.VISTA_Y + 0.025, -150.63))
	_h._add_split_rail_fence(g, "VistaBal_E", Vector3(61.25, _h.VISTA_Y + 0.025, -153.50), Vector3(61.25, _h.VISTA_Y + 0.025, -150.63))
	_h._add_split_rail_fence(g, "VistaDeck_SW", Vector3(54.23, _h.VISTA_Y, -153.65), Vector3(55.45, _h.VISTA_Y, -153.65))
	_h._add_split_rail_fence(g, "VistaDeck_SE", Vector3(61.35, _h.VISTA_Y, -153.65), Vector3(64.07, _h.VISTA_Y, -153.65))
	_h._add_split_rail_fence(g, "VistaDeck_W", Vector3(53.95, _h.VISTA_Y, -158.45), Vector3(53.95, _h.VISTA_Y, -153.65))
	_h._add_split_rail_fence(g, "VistaDeck_N", Vector3(53.95, _h.VISTA_Y, -163.35), Vector3(64.07, _h.VISTA_Y, -163.35))
	_h._add_split_rail_fence(g, "VistaDeck_E", Vector3(64.35, _h.VISTA_Y, -163.35), Vector3(64.35, _h.VISTA_Y, -153.65))

	# 3D Brass Spyglass on Tripod at (+58.0, 10.6, -152.2) pointing straight south toward Cross-Sea Bridge & Windbell City!
	var sg: Node3D = Node3D.new()
	sg.name = "VistaBrassSpyglass"
	sg.position = Vector3(58.0, _h.VISTA_Y + 0.025, -152.2)
	sg.rotation_degrees.y = 18.0
	g.add_child(sg)
	for li in range(3):
		var la: float = float(li) * 120.0
		_h._mats.add_solid_prop_box(sg, "TripodLeg_%d" % li, Vector3(cos(deg_to_rad(la)) * 0.16, 0.56, sin(deg_to_rad(la)) * 0.16), Vector3(0.08, 1.18, 0.08), Vector3(12.0, -la + 90.0, 0.0), "timber_beam_dark", 1.2, Color.WHITE, _h.LAYER_SOLID, true)
	_h._mats.add_solid_prop_box(sg, "SpyglassMount", Vector3(0.0, 1.15, 0.0), Vector3(0.22, 0.18, 0.22), Vector3.ZERO, "plaster_warm_ochre", 0.6, Color(1.24, 0.98, 0.42), _h.LAYER_SOLID, true)
	_h._mats.add_solid_prop_box(sg, "SpyglassBarrel", Vector3(0.0, 1.28, 0.08), Vector3(0.16, 0.16, 0.92), Vector3(-6.0, 0.0, 0.0), "plaster_warm_ochre", 0.8, Color(1.30, 1.04, 0.46), _h.LAYER_SOLID, true)
	_h._record_audit("vista_brass_spyglass", "prop", Vector3(58.0, _h.VISTA_Y + 0.025, -152.2), Vector3(0.6, 1.4, 0.9), _h.VISTA_Y + 0.025, sg)

	# Vista Plaque Pedestal at (+58.0, 10.6, -156.8) + Bench & Lantern
	_h._mats.add_solid_prop_box(g, "VistaPlaquePedestal", Vector3(58.0, _h.VISTA_Y + 0.51, -156.8), Vector3(0.92, 1.10, 0.54), Vector3.ZERO, "curb_stone", 1.6, Color(0.98, 0.95, 0.90), _h.LAYER_SOLID, true)
	_h._record_audit("vista_plaque_pedestal", "prop", Vector3(58.0, _h.VISTA_Y, -156.8), Vector3(0.92, 1.10, 0.54), _h.VISTA_Y, g)
	_h._build_log_bench(g, "VistaBench", Vector3(62.4, _h.VISTA_Y, -158.0), -90.0)
	_h._add_outskirts_lantern_post(g, "VistaLamp", Vector3(55.0, _h.VISTA_Y, -154.6), 35.0, true, 1.50, 13.0, 1.7)
	_h._record_audit("bridge_vista_overlook", "landmark", Vector3(58.0, _h.VISTA_Y, -158.0), Vector3(10.5, 2.0, 10.0), _h.VISTA_Y, g)


# ---------------------------------------------------------------------------
# C4. Zone 4 — North Ancient Wind-Carved Ruins (x=-34..+34, z=-236..-276, Y=12m)
# ---------------------------------------------------------------------------


func _build_zone4_ancient_ruins() -> void:
	var g: Node3D = _h._make_group("Zone4_NorthAncientRuins")

	# 1. Wide Grand Weathered Stone Steps (x = -6..+6, z = -222.2..-236.0, Y = 9.025 -> 12.0m)
	var st_p0: Vector3 = Vector3(0.0, _h.BASE_Y - 0.015, -222.20)
	var st_p1: Vector3 = Vector3(0.0, _h.RUINS_Y - 0.04, -236.00)
	_h._mats.add_stair_flight(g, "Outskirts_RuinsGrandStair", st_p0, st_p1, 12.0, 16, "plaza_flagstone", "stone_foundation", 3.6, true, true)
	for sgn: float in [-1.0, 1.0]:
		_h._add_sloped_z_slab(
			g, "RuinsStair_Cheek_%d" % int(sgn),
			sgn * 6.32 - 0.28, sgn * 6.32 + 0.28, -222.20, -236.00,
			_h.BASE_Y + 0.96, _h.RUINS_Y + 0.96, _h.BASE_Y - 0.15, _h.BASE_Y - 0.15,
			"stone_foundation", 2.8, Color(0.92, 0.90, 0.86), _h.LAYER_SOLID | _h.LAYER_GUARDRAIL
		)
	_h._add_wilderness_stone_cairn(g, "RuinsStairCairn_BotL", Vector3(-6.8, _h.BASE_Y, -222.0), 1.18, 14.0, false)
	_h._add_wilderness_stone_cairn(g, "RuinsStairCairn_BotR", Vector3( 6.8, _h.BASE_Y, -222.0), 1.18, -14.0, false)
	_h._add_wilderness_stone_cairn(g, "RuinsStairCairn_TopL", Vector3(-6.8, _h.RUINS_Y, -236.5), 1.24, 22.0, false)
	_h._add_wilderness_stone_cairn(g, "RuinsStairCairn_TopR", Vector3( 6.8, _h.RUINS_Y, -236.5), 1.24, -22.0, false)

	# Southern retaining stone wall flanking Grand Steps along z = -236.0 (x = -37..-6.72 & +6.72..+34) + chasm fill at [-37..-34]
	_h._add_grounded_box(g, "Outskirts_RuinsChasmFillW_Ground", -36.96, -34.04, -248.00, -236.04, _h.SEABED_Y, _h.RUINS_Y, "grass_terrace_wheat", 4.4, Color(0.96, 1.00, 0.92), _h.LAYER_WALKABLE | _h.LAYER_SOLID)
	_h._add_retaining_parapet_z(g, "RuinsSouthWallExt_W", -37.10, -34.08, -236.00, _h.BASE_Y, _h.RUINS_Y)
	_h._add_guard_line_22(g, "RuinsSouthCorner_Guard22_W", Vector3(-37.45, _h.BASE_Y, -235.85), Vector3(-33.60, _h.BASE_Y, -235.85))
	_h._add_retaining_parapet_z(g, "RuinsSouthWall_W", -34.00, -6.72, -236.00, _h.BASE_Y, _h.RUINS_Y)
	_h._add_retaining_parapet_z(g, "RuinsSouthWall_E",  6.72, 34.00, -236.00, _h.BASE_Y, _h.RUINS_Y)

	# 2. Monolithic Carved Twin-Pillar Stone Ruin Archway at z = -243.0 (clear of skeleton patrol rings!)
	var arch_z: float = -243.0
	for sgn_a: float in [-1.0, 1.0]:
		var atag: String = "W" if sgn_a < 0.0 else "E"
		var ax: float = sgn_a * 6.80
		_h._mats.add_solid_prop_box(g, "RuinArchPlinth_%s" % atag, Vector3(ax, _h.RUINS_Y + 0.25, arch_z), Vector3(2.10, 0.56, 2.10), Vector3.ZERO, "curb_stone", 2.4, Color(0.92, 0.90, 0.85), _h.LAYER_SOLID, true)
		_h._mats.add_solid_prop_box(g, "RuinArchPillar_%s" % atag, Vector3(ax, _h.RUINS_Y + 3.10, arch_z), Vector3(1.68, 5.20, 1.68), Vector3.ZERO, "stone_foundation", 3.0, Color(0.88, 0.87, 0.84), _h.LAYER_SOLID, true)
		_h._mats.add_solid_prop_box(g, "RuinArchCap_%s" % atag, Vector3(ax, _h.RUINS_Y + 5.88, arch_z), Vector3(2.04, 0.42, 2.04), Vector3.ZERO, "curb_stone", 2.4, Color(0.95, 0.93, 0.88), _h.LAYER_SOLID, true)
	_h._mats.add_solid_prop_box(g, "RuinArchLintel", Vector3(0.0, _h.RUINS_Y + 6.52, arch_z), Vector3(16.00, 0.92, 1.88), Vector3.ZERO, "curb_stone", 3.2, Color(0.92, 0.90, 0.86), _h.LAYER_SOLID, true)
	_h._mats.add_solid_prop_box(g, "RuinArchKeystone", Vector3(0.0, _h.RUINS_Y + 7.22, arch_z), Vector3(1.40, 0.58, 2.08), Vector3.ZERO, "curb_stone", 1.8, Color(0.98, 0.96, 0.90), _h.LAYER_SOLID, true)
	_h._record_audit("ruin_arch_pillar_w", "landmark", Vector3(-6.80, _h.RUINS_Y, arch_z), Vector3(2.10, 7.4, 2.10), _h.RUINS_Y, g)
	_h._record_audit("ruin_arch_pillar_e", "landmark", Vector3(6.80, _h.RUINS_Y, arch_z), Vector3(2.10, 7.4, 2.10), _h.RUINS_Y, g)

	# 3. 8 Broken Fluted Stone Columns strictly outside skeleton patrol loops (x=+-10..+-16, z=-248..-262)
	var col_specs: Array[Array] = [
		[-8.5, -241.0, 3.2], [ 8.5, -241.0, 2.6],
		[-20.5, -247.0, 3.8], [20.5, -247.0, 2.9],
		[-20.5, -257.0, 2.4], [20.5, -257.0, 3.6],
		[-8.5, -266.0, 3.4], [ 8.5, -266.0, 2.8],
	]
	for ci in range(col_specs.size()):
		var cs: Array = col_specs[ci]
		var cx: float = float(cs[0])
		var cz: float = float(cs[1])
		var ch: float = float(cs[2])
		var col_n: Node3D = Node3D.new()
		col_n.name = "RuinFlutedColumn_%d" % ci
		col_n.position = Vector3(cx, _h.RUINS_Y, cz)
		g.add_child(col_n)
		_h._mats.add_solid_prop_box(col_n, "ColBase", Vector3(0.0, 0.22, 0.0), Vector3(1.38, 0.48, 1.38), Vector3.ZERO, "curb_stone", 2.0, Color(0.90, 0.89, 0.86), _h.LAYER_SOLID, true)
		_h._mats.add_solid_cylinder(col_n, "ColShaft", Vector3(0.0, 0.44, 0.0), 0.52, ch, "curb_stone", 8, 2.4, Color(0.92, 0.90, 0.86), _h.LAYER_SOLID, true)
		var vn: Node3D = _Trees3D.add_3d_cliff_vine(col_n, _h._mats, "ColVine_%d" % ci, Vector3(0.32, ch * 0.72, 0.32), Vector3(0.62, 0.75, 0.62), float(ci) * 45.0)
		_h._upgrade_foliage_to_r29_low_sway(vn)
		_h._record_audit("ruin_column_%d" % ci, "prop", Vector3(cx, _h.RUINS_Y, cz), Vector3(1.38, ch + 0.44, 1.38), _h.RUINS_Y, col_n)

	# 4. Glowing Cyan-Gold Rune Obelisk at (0.0, 12.0, -254.0)
	_build_rune_obelisk(g, Vector3(0.0, _h.RUINS_Y, -254.0))

	# 5. Mossy Ruin Boulders framing the courtyard corners
	for rb_spec: Array in [
		[-25.5, -240.0, Vector3(1.1, 1.0, 1.1), 15.0, false],
		[ 25.5, -240.0, Vector3(1.2, 1.1, 1.0), -22.0, true],
		[-25.5, -267.0, Vector3(1.3, 1.1, 1.2), 48.0, true],
		[ 25.5, -267.0, Vector3(1.2, 1.0, 1.2), -54.0, false],
	]:
		_h._add_outskirts_boulder(
			g, "RuinBoulder_%.0f_%.0f" % [float(rb_spec[0]), float(rb_spec[1])],
			Vector3(float(rb_spec[0]), _h.RUINS_Y - 0.15, float(rb_spec[1])),
			rb_spec[2] as Vector3, float(rb_spec[3]), bool(rb_spec[4]), _h.RUINS_Y + 0.1, _h.RUINS_Y
		)


func _build_rune_obelisk(parent: Node3D, pos: Vector3) -> void:
	var ob: Node3D = Node3D.new()
	ob.name = "AncientRuneObelisk"
	ob.position = pos
	parent.add_child(ob)

	_h._mats.add_solid_prop_box(ob, "ObeliskDais1", Vector3(0.0, 0.11, 0.0), Vector3(3.10, 0.26, 3.10), Vector3.ZERO, "curb_stone", 2.4, Color(0.92, 0.90, 0.86), _h.LAYER_SOLID, true)
	_h._mats.add_solid_prop_box(ob, "ObeliskDais2", Vector3(0.0, 0.34, 0.0), Vector3(2.10, 0.24, 2.10), Vector3.ZERO, "stone_foundation", 2.2, Color(0.86, 0.85, 0.82), _h.LAYER_SOLID, true)
	_h._mats.add_solid_prop_box(ob, "ObeliskShaft", Vector3(0.0, 2.38, 0.0), Vector3(1.04, 3.88, 1.04), Vector3.ZERO, "curb_stone", 2.2, Color(0.90, 0.92, 0.94), _h.LAYER_SOLID, true)
	_h._mats.add_solid_prop_box(ob, "ObeliskCrown", Vector3(0.0, 4.46, 0.0), Vector3(0.76, 0.32, 0.76), Vector3.ZERO, "curb_stone", 1.6, Color(0.96, 0.96, 0.94), _h.LAYER_SOLID, true)

	# Glowing cyan & gold rune inlay collars
	var cyan_mat: ShaderMaterial = _h._mats.get_world_mat("plaster_sage_trim", Vector2.ONE, Color(0.45, 1.32, 1.40), false, false, 1.75, Color(0.32, 0.92, 1.0))
	var gold_mat: ShaderMaterial = _h._mats.get_world_mat("plaster_warm_ochre", Vector2.ONE, Color(1.42, 1.18, 0.44), false, false, 1.55, Color(1.0, 0.84, 0.32))
	for ry: float in [1.45, 2.55, 3.65]:
		var rmi: MeshInstance3D = MeshInstance3D.new()
		rmi.name = "RuneBand_%.2f" % ry
		rmi.mesh = _h._mats._build_uv_box_mesh(Vector3(1.12, 0.14, 1.12), 1.0, 0.5, cyan_mat if ry < 3.0 else gold_mat)
		rmi.position = Vector3(0.0, ry, 0.0)
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ob.add_child(rmi)
		_h._mats.mark_no_batch(rmi)

	_h._obelisk_crystal = MeshInstance3D.new()
	_h._obelisk_crystal.name = "ObeliskFloatingCrystal"
	_h._obelisk_crystal.mesh = _h._mats._build_uv_box_mesh(Vector3(0.34, 0.52, 0.34), 0.5, 0.5, cyan_mat)
	_h._obelisk_crystal.position = Vector3(0.0, 4.92, 0.0)
	_h._obelisk_crystal.rotation_degrees = Vector3(15.0, 45.0, 15.0)
	_h._obelisk_crystal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ob.add_child(_h._obelisk_crystal)
	_h._mats.mark_no_batch(_h._obelisk_crystal)

	_h._obelisk_light = OmniLight3D.new()
	_h._obelisk_light.name = "ObeliskRuneLight"
	_h._obelisk_light.position = Vector3(0.0, 3.20, 0.90)
	_h._obelisk_light.light_color = Color("#7CEEFF")
	_h._obelisk_light.light_energy = 1.90
	_h._obelisk_light.omni_range = 13.0
	_h._obelisk_light.omni_attenuation = 1.15
	_h._obelisk_light.shadow_enabled = false
	ob.add_child(_h._obelisk_light)
	_h._outskirts_lights.append(_h._obelisk_light)

	_h._record_audit("ancient_rune_obelisk", "landmark", pos, Vector3(3.1, 5.2, 3.1), pos.y, ob)


# ---------------------------------------------------------------------------
# C5. Zone 5 — North Pass Reserved World-Exit & Continuous Perimeters
# ---------------------------------------------------------------------------


func _build_zone5_north_pass_and_perimeters() -> void:
	var g: Node3D = _h._make_group("Zone5_NorthPassAndPerimeters")

	# Sculpted layered alpine rock outcrops & stepped stone canyon bastions flanking North Pass (0 flat greybox cubes!)
	for sgn: float in [-1.0, 1.0]:
		var tag: String = "W" if sgn < 0.0 else "E"
		_h._mats.add_solid_prop_box(g, "PassStoneWing_%s" % tag, Vector3(sgn * 15.20, _h.PASS_Y + 0.90, -283.20), Vector3(12.80, 1.80, 12.40), Vector3.ZERO, "stone_foundation", 4.2, Color(0.88, 0.88, 0.85), _h.LAYER_SOLID, true)
		_h._mats.add_solid_prop_box(g, "PassStoneWingCope_%s" % tag, Vector3(sgn * 15.20, _h.PASS_Y + 1.94, -283.20), Vector3(13.00, 0.28, 12.60), Vector3.ZERO, "curb_stone", 3.2, Color(0.95, 0.93, 0.89), _h.LAYER_SOLID, true)
		_h._mats.add_solid_prop_box(g, "PassButtressPier_%s" % tag, Vector3(sgn * 8.15, _h.PASS_Y + 1.32, -281.20), Vector3(1.00, 2.64, 1.40), Vector3.ZERO, "stone_foundation", 2.8, Color(0.90, 0.90, 0.87), _h.LAYER_SOLID, true)
		_h._mats.add_solid_prop_box(g, "PassBoundaryPillar_%s" % tag, Vector3(sgn * 5.20, _h.PASS_Y + 1.85, -282.5), Vector3(1.15, 3.80, 1.15), Vector3.ZERO, "curb_stone", 2.4, Color(0.95, 0.93, 0.89), _h.LAYER_SOLID, true)
		for pr_low: Array in [
			["0", sgn * 6.80, _h.PASS_Y - 0.16, -278.0, Vector3(1.5, 1.8, 1.4), sgn * 22.0, true],
			["1", sgn * 24.80, _h.PASS_Y - 0.08, -280.5, Vector3(2.1, 2.4, 2.0), sgn * -34.0, true],
			["2", sgn * 24.40, _h.PASS_Y - 0.22, -287.2, Vector3(2.0, 2.2, 1.9), sgn * 48.0, false],
		]:
			_h._add_outskirts_boulder(
				g, "PassRockLow_%s_%s" % [tag, str(pr_low[0])],
				Vector3(float(pr_low[1]), float(pr_low[2]), float(pr_low[3])),
				pr_low[4] as Vector3, float(pr_low[5]), bool(pr_low[6]), _h.PASS_Y + 0.3, _h.PASS_Y
			)
		var cope_top: float = _h.PASS_Y + 2.08
		for pr_hi: Array in [
			["0", sgn * 11.40, cope_top - 0.14, -279.2, Vector3(1.6, 2.0, 1.5), sgn * -18.0, false],
			["1", sgn * 17.60, cope_top - 0.24, -283.8, Vector3(2.1, 2.5, 2.0), sgn * 32.0, true],
			["2", sgn * 11.60, cope_top - 0.06, -287.0, Vector3(1.5, 1.8, 1.5), sgn * 62.0, false],
		]:
			_h._add_outskirts_boulder(
				g, "PassRockHigh_%s_%s" % [tag, str(pr_hi[0])],
				Vector3(float(pr_hi[1]), float(pr_hi[2]), float(pr_hi[3])),
				pr_hi[4] as Vector3, float(pr_hi[5]), bool(pr_hi[6]), cope_top + 0.3, cope_top
			)

	# Timber Frontier Archway & Lantern Signpost at (0, 12.5, -284.0)
	var arch: Node3D = Node3D.new()
	arch.name = "NorthPassFrontierArchway"
	arch.position = Vector3(0.0, _h.PASS_Y, -284.0)
	g.add_child(arch)
	for ax: float in [-3.85, 3.85]:
		_h._mats.add_solid_prop_box(arch, "ArchPost_%.1f" % ax, Vector3(ax, 2.35, 0.0), Vector3(0.46, 4.80, 0.46), Vector3.ZERO, "timber_beam_dark", 2.2, Color.WHITE, _h.LAYER_SOLID, true)
	_h._mats.add_solid_prop_box(arch, "ArchCrossbeam", Vector3(0.0, 4.65, 0.0), Vector3(8.80, 0.48, 0.56), Vector3.ZERO, "timber_beam_dark", 2.4, Color.WHITE, _h.LAYER_SOLID, true)
	_h._mats.add_sloped_roof(arch, "ArchCanopyRoof", Vector3(0.0, 4.92, 0.0), 9.20, 1.30, 0.72, 0.0, "roof_terracotta", 2.2, Color.WHITE, true, false, "timber_beam_dark", true)
	var c_al: int = arch.get_child_count()
	_Props3D.add_3d_lantern(arch, _h._mats, "PassCenterLantern", Vector3(0.0, 4.02, 0.0), 0.46, 0.56, 1.60, true)
	for ci in range(c_al, arch.get_child_count()):
		_h._rename_child_meshes_prefix(arch.get_child(ci), "Lantern_")
	var c_ab: int = arch.get_child_count()
	_Kit30.add_pennant_banner(arch, _h._mats, "PassBanner_W", Vector3(-3.45, 2.75, 0.34), 0.72, 1.48, 0.0, "teal_festival", true)
	_Kit30.add_pennant_banner(arch, _h._mats, "PassBanner_E", Vector3( 3.45, 2.75, 0.34), 0.72, 1.48, 0.0, "teal_festival", true)
	for ci in range(c_ab, arch.get_child_count()):
		_h._rename_child_meshes_prefix(arch.get_child(ci), "Banner_")

	var pl: OmniLight3D = OmniLight3D.new()
	pl.name = "NorthPassLanternLight"
	pl.position = Vector3(0.0, 4.10, 0.45)
	pl.light_color = Color("#FFD288")
	pl.light_energy = 1.65
	pl.omni_range = 14.0
	pl.shadow_enabled = false
	arch.add_child(pl)
	_h._register_light(pl, true, 0.07, 2.4)
	_h._record_audit("north_pass_post_w", "landmark", Vector3(-3.85, _h.PASS_Y, -284.0), Vector3(0.5, 4.8, 0.5), _h.PASS_Y, arch)
	_h._record_audit("north_pass_post_e", "landmark", Vector3(3.85, _h.PASS_Y, -284.0), Vector3(0.5, 4.8, 0.5), _h.PASS_Y, arch)

	# Continuous Perimeter Guardrails & Boundary Rock Barriers (ZERO fall-off anywhere!)
	# 1) Southern coast fences
	_h._add_split_rail_fence(g, "CoastFence_W", Vector3(-86.5, _h.BASE_Y, -153.8), Vector3(-6.0, _h.BASE_Y, -153.8))
	_h._add_split_rail_fence(g, "CoastFence_ME", Vector3(6.0, _h.BASE_Y, -153.8), Vector3(47.3, _h.BASE_Y, -153.8))
	_h._add_split_rail_fence(g, "CoastFence_VistaLip", Vector3(52.7, _h.BASE_Y, -153.8), Vector3(53.80, _h.BASE_Y, -153.8))
	_h._add_split_rail_fence(g, "CoastFence_E", Vector3(64.8, _h.BASE_Y, -153.8), Vector3(86.5, _h.BASE_Y, -153.8))
	# 2) Outer West (-86.8) and East (+86.8) plateau perimeter fences
	_h._add_split_rail_fence(g, "WestEdgeFence_S", Vector3(-86.8, _h.BASE_Y, -183.6), Vector3(-86.8, _h.BASE_Y, -153.8))
	_h._add_split_rail_fence(g, "WestShoulderClose_S", Vector3(-87.6, _h.BASE_Y, -183.8), Vector3(-85.5, _h.BASE_Y, -183.8))
	_h._mats.add_world_collider_box(g, "WestShoulderRim_Guard22", Vector3(-87.55, _h.BASE_Y + 2.0, -216.0), Vector3(0.60, 4.0, 65.4), 0.0, _h.LAYER_GUARDRAIL, true)
	_h._mats.add_world_collider_box(g, "WestShoulderClose_N_Guard22", Vector3(-86.5, _h.BASE_Y + 2.0, -248.0), Vector3(2.40, 4.0, 0.60), 0.0, _h.LAYER_GUARDRAIL, true)
	_h._add_split_rail_fence(g, "WestEdgeFence_T1", Vector3(-85.4, _h.WHEAT_T1_Y, -215.6), Vector3(-85.4, _h.WHEAT_T1_Y, -184.4))
	_h._add_split_rail_fence(g, "WestEdgeFence_T2", Vector3(-85.4, _h.WHEAT_T2_Y, -247.6), Vector3(-85.4, _h.WHEAT_T2_Y, -216.4))
	_h._add_split_rail_fence(g, "NWRidgeWestFence", Vector3(-87.0, 12.60, -289.4), Vector3(-87.0, 12.60, -247.6))
	_h._add_split_rail_fence(g, "NWRidgeNorthFence", Vector3(-87.0, 12.60, -289.4), Vector3(-34.26, 12.60, -289.4))
	_h._add_split_rail_fence(g, "EastEdgeFence_Main", Vector3(86.8, _h.BASE_Y, -245.5), Vector3(86.8, _h.BASE_Y, -153.8))
	_h._add_split_rail_fence(g, "EastEdgeFence_Spring", Vector3(86.8, 11.60, -289.6), Vector3(86.8, 11.60, -246.2))
	_h._add_split_rail_fence(g, "BrookSpringNorthFence", Vector3(34.4, 11.60, -289.6), Vector3(86.8, 11.60, -289.6))
	# 3) Ruins side rim fences & North edge fences / canyon pass diagonal funnel rails (0 dead-end wall snags!)
	_h._add_split_rail_fence(g, "RuinsEdgeFence_W", Vector3(-33.84, _h.RUINS_Y, -275.8), Vector3(-33.84, _h.RUINS_Y, -236.1))
	_h._add_split_rail_fence(g, "RuinsEdgeFence_E", Vector3( 33.4, _h.RUINS_Y, -275.5), Vector3( 33.4, _h.RUINS_Y, -236.5))
	_h._add_split_rail_fence(g, "NorthPassFunnel_W", Vector3(-33.8, _h.PASS_Y, -286.2), Vector3(-5.2, _h.PASS_Y, -289.9))
	_h._add_split_rail_fence(g, "NorthPassFunnel_E", Vector3( 5.2, _h.PASS_Y, -289.9), Vector3(33.8, _h.PASS_Y, -286.2))
	_h._add_split_rail_fence(g, "NorthPassEndRail", Vector3(-8.0, _h.PASS_Y, -288.2), Vector3(8.0, _h.PASS_Y, -288.2))
	_h._add_outskirts_boulder(g, "PassBarrierBoulder_W", Vector3(-5.8, _h.PASS_Y - 0.15, -288.6), Vector3(1.1, 1.0, 1.0), 25.0, true, _h.PASS_Y + 0.1, _h.PASS_Y)
	_h._add_outskirts_boulder(g, "PassBarrierBoulder_E", Vector3( 5.8, _h.PASS_Y - 0.15, -288.6), Vector3(1.1, 1.0, 1.0), -30.0, false, _h.PASS_Y + 0.1, _h.PASS_Y)


# ---------------------------------------------------------------------------
# D. 28 Well-Spaced R28 3D Trees + ~3,200 3D Wheat Stalks + ~2,800 3D Grass/Flowers
# ---------------------------------------------------------------------------


func _build_outskirts_treasure_chests() -> void:
	var g: Node3D = _h._make_group("Outskirts_TreasureChests")
	var specs: Array[Dictionary] = [
		{
			"id": "chest_outskirts_wheat_mill", "name_zh": "麦田风车磨坊宝箱",
			"pos": Vector3(-65.5, _h.WHEAT_T1_Y, -206.0), "yaw": 45.0,
			"gold": 180, "item_id": "wheat_amulet", "item_name": "晨风麦穗护符",
		},
		{
			"id": "chest_outskirts_brook_glade", "name_zh": "翠溪林间宝箱",
			"pos": Vector3(71.0, _h.BASE_Y, -218.0), "yaw": -135.0,
			"gold": 200, "item_id": "brook_elixir", "item_name": "翠溪治愈圣水",
		},
		{
			"id": "chest_outskirts_ancient_ruins", "name_zh": "古代风蚀遗迹宝箱",
			"pos": Vector3(22.5, _h.RUINS_Y, -262.0), "yaw": -90.0,
			"gold": 300, "item_id": "ancient_bell_shard", "item_name": "古风铃遗迹残片",
		},
	]

	var gold_pile_mat: ShaderMaterial = _h._mats.get_world_mat("plaster_warm_ochre", Vector2.ONE, Color(1.38, 1.12, 0.34), false, false, 1.45, Color(1.0, 0.84, 0.22))
	var ruby_gem_mat: ShaderMaterial = _h._mats.get_world_mat("plaster_warm_ochre", Vector2.ONE, Color(1.30, 0.22, 0.30), false, false, 1.65, Color(1.0, 0.20, 0.32))
	var sparkle_mat: ShaderMaterial = _h._mats.get_world_mat("plaster_warm_ochre", Vector2.ONE, Color(1.45, 1.28, 0.55), false, false, 1.90, Color(1.0, 0.92, 0.45))

	for si in range(specs.size()):
		var sp: Dictionary = specs[si]
		var cid: String = str(sp["id"])
		var cname: String = str(sp["name_zh"])
		var cpos: Vector3 = sp["pos"] as Vector3

		var root: Node3D = Node3D.new()
		root.name = cid
		root.position = cpos
		root.rotation_degrees.y = float(sp["yaw"])
		g.add_child(root)
		_h._mats.mark_no_batch(root)

		_h._mats.add_solid_prop_box(root, "ChestBase", Vector3(0.0, 0.17, 0.0), Vector3(0.96, 0.34, 0.62), Vector3.ZERO, "wood_oak_furniture", 1.2, Color(0.84, 0.62, 0.40), _h.LAYER_SOLID, false)
		for bx: float in [-0.36, 0.36]:
			_h._mats.add_solid_prop_box(root, "BrassBand_%.2f" % bx, Vector3(bx, 0.20, 0.0), Vector3(0.08, 0.34, 0.66), Vector3.ZERO, "plaster_warm_ochre", 0.6, Color(1.28, 1.04, 0.42), _h.LAYER_SOLID, false)
		_h._mats.add_solid_prop_box(root, "BrassLock", Vector3(0.0, 0.28, 0.33), Vector3(0.16, 0.16, 0.05), Vector3.ZERO, "plaster_warm_ochre", 0.5, Color(1.32, 1.08, 0.46), _h.LAYER_SOLID, false)

		var lid_piv: Node3D = Node3D.new()
		lid_piv.name = "LidPivot"
		lid_piv.position = Vector3(0.0, 0.37, -0.31)
		root.add_child(lid_piv)
		_h._mats.mark_no_batch(lid_piv)

		var lid_mi: MeshInstance3D = MeshInstance3D.new()
		lid_mi.name = "ChestLid"
		lid_mi.mesh = _h._mats.make_box_mesh(Vector3(0.98, 0.22, 0.64), "wood_oak_furniture", 1.2, Color(0.90, 0.68, 0.44))
		lid_mi.position = Vector3(0.0, 0.11, 0.31)
		lid_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		lid_piv.add_child(lid_mi)

		for lbx: float in [-0.36, 0.36]:
			var band_mi: MeshInstance3D = MeshInstance3D.new()
			band_mi.name = "LidBrass_%.2f" % lbx
			band_mi.mesh = _h._mats.make_box_mesh(Vector3(0.08, 0.22, 0.68), "plaster_warm_ochre", 0.6, Color(1.28, 1.04, 0.42))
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
			g_mi.mesh = _h._mats._build_uv_box_mesh(gp_spec[2] as Vector3, 0.5, 0.5, ruby_gem_mat if bool(gp_spec[4]) else gold_pile_mat)
			g_mi.position = gp_spec[1] as Vector3
			g_mi.rotation_degrees = gp_spec[3] as Vector3
			g_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			gold_int.add_child(g_mi)

		var gem_mi: MeshInstance3D = MeshInstance3D.new()
		gem_mi.name = "TreasureGem"
		gem_mi.mesh = _h._mats._build_uv_box_mesh(Vector3(0.20, 0.20, 0.20), 0.5, 0.5, gold_pile_mat)
		gem_mi.position = Vector3(0.0, 0.62, 0.0)
		gem_mi.rotation_degrees = Vector3(15.0, 45.0, 15.0)
		gem_mi.visible = false
		gem_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(gem_mi)

		var sparkles: Array[MeshInstance3D] = []
		for spi in range(4):
			var sp_mi: MeshInstance3D = MeshInstance3D.new()
			sp_mi.name = "Sparkle_%d" % spi
			sp_mi.mesh = _h._mats._build_uv_box_mesh(Vector3(0.075, 0.075, 0.075), 0.5, 0.5, sparkle_mat)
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
		_h._outskirts_lights.append(gl)

		var col_b: StaticBody3D = StaticBody3D.new()
		col_b.name = cid + "_Col"
		col_b.collision_layer = _h.LAYER_SOLID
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
		_h._treasure_chests.append(entry)
		_h._chest_by_id[cid] = entry
		_h._chest_anim_entries.append({
			"id": cid, "lid_pivot": lid_piv, "light": gl, "gem": gem_mi,
			"gold_interior": gold_int, "sparkles": sparkles,
			"cur_deg": 0.0, "target_deg": 0.0, "opened": false, "phase": float(si) * 0.7,
		})
		_h._record_audit("treasure_" + cid, "prop", cpos, Vector3(1.0, 0.62, 0.66), cpos.y, root)


func _register_outskirts_npcs_and_interactions() -> void:
	_h._shop_anchors.assign([
		{
			"id": "outskirts_caravan_shop",
			"name": "北郊行商驿站补给摊",
			"title": "北郊行商驿站补给摊 · 野外药水与口粮",
			"service": "item_shop",
			"shop_type": "item",
			"npc_id": "outskirts_caravan_master",
			"pos": Vector3(19.2, _h.BASE_Y, -172.0),
			"yaw_deg": -135.0,
			"radius": 2.9,
			"label": "[E] 商队补给摊 · 购买野外药水与口粮",
			"prompt": "[E] 商队补给摊 · 购买野外药水与口粮",
		}
	])

	_h._npc_anchors.assign([
		{
			"id": "outskirts_bridge_guard", "char_key": "guard_rain",
			"name": "北桥哨所守卫 科林", "name_zh": "北桥哨所守卫 科林",
			"role": "跨海北桥哨兵", "service": "", "tier": "北郊",
			"pos": Vector3(4.8, _h.BASE_Y, -157.5), "yaw_deg": -25.0,
			"shop_id": "", "dialogue_id": "outskirts_bridge_guard_talk",
			"lines": [
				"欢迎跨过北门四拱跨海石桥！这片商队驿站周边有哨所巡防，非常安全。",
				"但再往北边超过一八四米线就是魔物活跃区了：西边麦田坡地有绿芽史莱姆，东边松林溪谷出没着灰鬃野狼，最北古遗迹更有哨兵骷髅守卫！",
			],
		},
		{
			"id": "outskirts_caravan_master", "char_key": "merchant",
			"name": "北郊商队大掌柜 霍尔", "name_zh": "北郊商队大掌柜 霍尔",
			"role": "远行商队掌柜", "service": "item_shop", "tier": "北郊",
			"pos": Vector3(17.0, _h.BASE_Y, -170.5), "yaw_deg": -135.0,
			"shop_id": "outskirts_caravan_shop", "dialogue_id": "outskirts_caravan_talk",
			"lines": [
				"北城门一开，我们商队的蓬车立刻沿着跨海石桥扎营到晨风北郊啦！",
				"我车上装满了刚运来的治疗草药、魔力以太与蜂蜜烤面包，往北探险前先补足行囊吧！",
			],
		},
		{
			"id": "outskirts_scout_bard", "char_key": "bard",
			"name": "远行游吟斥候 艾略特", "name_zh": "远行游吟斥候 艾略特",
			"role": "北郊斥候诗人", "service": "", "tier": "北郊",
			"pos": Vector3(-15.5, _h.BASE_Y, -171.0), "yaw_deg": 35.0,
			"shop_id": "", "dialogue_id": "outskirts_scout_bard_talk",
			"lines": [
				"东边那座悬挑在悬崖上的风铃望远镜观景台，是整片北郊最适合回望晨风王都全景的地方！",
				"沿着中央石道一直向北走上石阶，还能看到在微风中低鸣的古代风蚀符文石碑与通往远方大陆的北方山口。",
			],
		},
		{
			"id": "outskirts_miller", "char_key": "patron_a",
			"name": "北郊风车磨坊主 格雷", "name_zh": "北郊风车磨坊主 格雷",
			"role": "麦田风车磨坊主", "service": "", "tier": "北郊",
			"pos": Vector3(-52.0, _h.WHEAT_T1_Y, -203.0), "yaw_deg": 110.0,
			"shop_id": "", "dialogue_id": "outskirts_miller_talk",
			"lines": [
				"看着西坡三层金色麦浪随风起伏，磨坊的四片大帆又稳稳转动起来，这才是晨风北郊最美的风景！",
				"不过最近麦田外缘常溜进来几只绿芽史莱姆啃露水，顺着磨坊后边绕过去倒还能寻到一只旧宝箱呢。",
			],
		},
		{
			"id": "outskirts_ruin_scholar", "char_key": "clara",
			"name": "遗迹学者 薇拉", "name_zh": "遗迹学者 薇拉",
			"role": "古代遗迹考据学者", "service": "", "tier": "北郊",
			"pos": Vector3(-12.0, _h.RUINS_Y, -238.5), "yaw_deg": 20.0,
			"shop_id": "", "dialogue_id": "outskirts_scholar_talk",
			"lines": [
				"请先留步！石环中央那座青金色符文石碑似乎在唤醒沉睡的古遗迹哨兵骷髅，千万别贸然靠近。",
				"从石碑上的风蚀铭文来看，古代先民曾将这座北郊祭坛与城内 +24m 晨风大圣堂的风铃共鸣相连……",
			],
		},
	])

	_h._interact_anchors.assign([
		{
			"id": "outskirts_vista_plaque", "kind": "summit_lore", "name": "悬崖望远镜观景台",
			"label": "[E] 望远镜观景台 · 眺望晨风王都全景",
			"pos": Vector3(58.0, _h.VISTA_Y, -156.8), "radius": 2.9,
			"line": "举起黄铜单筒望远镜向南远眺：四拱跨海石桥稳稳架在翡翠海峡之上，敞开的北城门后方依次矗立着 +9m 商业环廊、+18m 风铃喷泉广场与 +24m 晨风大圣堂和巨风车！",
		},
		{
			"id": "outskirts_ruin_obelisk", "kind": "chapel_lore", "name": "古代风蚀符文石碑",
			"label": "[E] 调查古代风蚀符文石碑",
			"pos": Vector3(0.0, _h.RUINS_Y, -251.5), "radius": 3.0,
			"line": "青金色晶体在风蚀石柱顶缓缓旋转，碑面铭刻着晨风历代守望者的古文契约：「当北门重开、海风再鸣，越过北方山口之人将踏上远方大陆的新征途。」",
		},
		{
			"id": "outskirts_north_pass_exit", "kind": "chapel_lore", "name": "晨风北方山口",
			"label": "[E] 晨风北方山口 · 前往远方大陆（预留切图出口）",
			"pos": Vector3(0.0, _h.PASS_Y, -284.0), "radius": 3.2,
			"line": "这里是晨风北境山谷的尽头——前方山道通往「晨风北方山口 · 远方大陆」下一张大地图（当前版本预留切图出口，敬请期待后续冒险章节！）。",
		},
	])


func _upgrade_r34_outskirts_materials() -> void:
	_h._r36_pbr_upgraded_count = 0
	var stack: Array[Node] = [_h._root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		for ch: Node in cur.get_children():
			stack.append(ch)
		if not (cur is MeshInstance3D) or (cur is MultiMeshInstance3D):
			continue
		var mi: MeshInstance3D = cur as MeshInstance3D
		if mi.mesh == null or mi.mesh.get_surface_count() <= 0:
			continue
		var nm: String = String(mi.name)
		if nm == "ObeliskFloatingCrystal" or "RuneBand" in nm or "Lantern_" in nm or "Water" in nm or "Cascade" in nm or "Flame" in nm:
			continue

		var orig_mat: Material = mi.material_override if mi.material_override != null else mi.mesh.surface_get_material(0)
		if not (orig_mat is ShaderMaterial):
			continue
		var sm: ShaderMaterial = orig_mat as ShaderMaterial
		var meta_k: String = str(sm.get_meta(Materials.META_MAT_KEY, ""))
		var parts: PackedStringArray = meta_k.split("|")
		if parts.size() < 2:
			continue
		var orig_tex: String = parts[1]
		var rel_path: String = String(_h._root.get_path_to(mi))
		var target_tex: String = _resolve_r36_upgrade_tex_key(orig_tex, nm, rel_path)
		if target_tex.is_empty():
			continue

		var uv_v: Variant = sm.get_shader_parameter("uv_scale")
		var uv_sc: Vector2 = (uv_v as Vector2) if (uv_v is Vector2) else Vector2.ONE
		var tint_v: Variant = sm.get_shader_parameter("tint")
		var tint_c: Color = (tint_v as Color) if (tint_v is Color) else Color.WHITE
		var ac: bool = bool(sm.get_shader_parameter("alpha_cutout")) if sm.get_shader_parameter("alpha_cutout") != null else false
		var em_s: float = float(sm.get_shader_parameter("emissive_strength")) if sm.get_shader_parameter("emissive_strength") != null else 0.0
		var em_v: Variant = sm.get_shader_parameter("emissive_color")
		var em_c: Color = (em_v as Color) if (em_v is Color) else Color(1.0, 0.86, 0.56)

		mi.material_override = _h._mats.get_world_mat(target_tex, uv_sc, tint_c, ac, false, em_s, em_c)
		if target_tex == "r36_outskirts_meadow_grass" and ("_Ground" in nm):
			_remap_slab_mesh_world_uv(mi, 4.4)
			_h._mats.mark_no_batch(mi)
			mi.material_override = _h._get_r41_terrain_mat(Vector4(0.0, -153.5, 0.0, -290.0), 3.6, 1.0)
		_h._r36_pbr_upgraded_count += 1


func _remap_slab_mesh_world_uv(mi: MeshInstance3D, tile_m: float) -> void:
	if mi == null or mi.mesh == null or mi.mesh.get_surface_count() <= 0:
		return
	var arr: Array = mi.mesh.surface_get_arrays(0)
	if arr.size() <= Mesh.ARRAY_TEX_UV:
		return
	var verts_v: Variant = arr[Mesh.ARRAY_VERTEX]
	var norms_v: Variant = arr[Mesh.ARRAY_NORMAL]
	var uvs_v: Variant = arr[Mesh.ARRAY_TEX_UV]
	if not (verts_v is PackedVector3Array) or not (norms_v is PackedVector3Array) or not (uvs_v is PackedVector2Array):
		return
	var verts: PackedVector3Array = verts_v as PackedVector3Array
	var norms: PackedVector3Array = norms_v as PackedVector3Array
	var uvs: PackedVector2Array = (uvs_v as PackedVector2Array).duplicate()
	var rel_xf: Transform3D = Transform3D.IDENTITY
	var cur: Node = mi
	while cur != null and cur != _h._root:
		if cur is Node3D:
			rel_xf = (cur as Node3D).transform * rel_xf
		cur = cur.get_parent()
	var safe_tile: float = maxf(0.5, tile_m)
	for vi: int in range(verts.size()):
		var wp: Vector3 = rel_xf * verts[vi]
		var wn: Vector3 = rel_xf.basis * norms[vi]
		if absf(wn.y) >= 0.72:
			uvs[vi] = Vector2(wp.x / safe_tile, wp.z / safe_tile)
		elif absf(wn.x) >= 0.72:
			uvs[vi] = Vector2(wp.z / safe_tile, -wp.y / safe_tile)
		else:
			uvs[vi] = Vector2(wp.x / safe_tile, -wp.y / safe_tile)
	var new_arr: Array = arr.duplicate()
	new_arr[Mesh.ARRAY_TEX_UV] = uvs
	var am: ArrayMesh = ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, new_arr)
	var orig_mat: Material = mi.mesh.surface_get_material(0)
	if orig_mat != null:
		am.surface_set_material(0, orig_mat)
	mi.mesh = am


func _upgrade_r36_highway_lantern_lights() -> void:
	var mainland: Node = _h._root.get_node_or_null("Outskirts_MainlandGround")
	if mainland == null:
		return
	var lamp_specs: Array[Array] = [
		["OutskirtsLamp_SW", 0.4],
		["OutskirtsLamp_ME", 2.1],
		["OutskirtsLamp_NW", 2.7],
		["OutskirtsLamp_NE", 3.2],
	]
	for ls: Array in lamp_specs:
		var lamp: Node3D = mainland.get_node_or_null(str(ls[0])) as Node3D
		if lamp == null or lamp.get_node_or_null("LampLight") != null:
			continue
		var ol: OmniLight3D = OmniLight3D.new()
		ol.name = "LampLight"
		ol.position = Vector3(0.0, 2.66, 0.34)
		ol.light_color = Color("#FFD288")
		ol.light_energy = 1.4
		ol.omni_range = 6.5
		ol.omni_attenuation = 1.25
		ol.shadow_enabled = false
		lamp.add_child(ol)
		_h._register_light(ol, true, 0.08, float(ls[1]))


func _resolve_r36_upgrade_tex_key(orig_tex: String, node_name: String, rel_path: String) -> String:
	match orig_tex:
		"grass_terrace_wheat":
			return "r36_outskirts_meadow_grass"
		"dirt_path_moss":
			return "r36_outskirts_dirt_edge"
		"cobble_street":
			return "r36_outskirts_cobble_road"
		"plaza_flagstone":
			return "r36_ruins_flagstone_weathered"
		"cliff_rock_strata":
			return "r36_outskirts_cliff_rock"
		"curb_stone", "stone_foundation":
			if "Zone4_NorthAncientRuins" in rel_path or "Bridgehead" in node_name:
				return "r36_ruins_carved_stone"
			if "PassStoneWing" in node_name or "PassButtressPier" in node_name:
				return "r36_outskirts_cliff_rock"
			if "PassBoundaryPillar" in node_name:
				return "r36_ruins_carved_stone"
			return ""
	return ""


# ---------------------------------------------------------------------------
# 2. Override 3D Outskirts Grass + Wildflowers + Add 3D Clover & Curb Tufts
# ---------------------------------------------------------------------------


func _build_faceted_diamond_crystal_mesh(radius_m: float, half_h: float, mat: Material) -> ArrayMesh:
	# Sculpted 8-sided faceted diamond bipyramid with beveled central girdle (crisp per-face normals!)
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides: int = 8
	var girdle_y: float = half_h * 0.24
	var top_tip: Vector3 = Vector3(0.0, half_h, 0.0)
	var bot_tip: Vector3 = Vector3(0.0, -half_h * 1.15, 0.0)

	for i: int in range(sides):
		var a0: float = float(i) / float(sides) * TAU
		var a1: float = float(i + 1) / float(sides) * TAU
		var u0: float = float(i) / float(sides)
		var u1: float = float(i + 1) / float(sides)
		var r_g0: Vector3 = Vector3(cos(a0) * radius_m, girdle_y, sin(a0) * radius_m)
		var r_g1: Vector3 = Vector3(cos(a1) * radius_m, girdle_y, sin(a1) * radius_m)
		var r_b0: Vector3 = Vector3(cos(a0) * radius_m * 0.90, -girdle_y * 0.55, sin(a0) * radius_m * 0.90)
		var r_b1: Vector3 = Vector3(cos(a1) * radius_m * 0.90, -girdle_y * 0.55, sin(a1) * radius_m * 0.90)

		# Upper crown facet (outward normal & CW front-face winding)
		var nu: Vector3 = (r_g1 - top_tip).cross(r_g0 - top_tip).normalized()
		st.set_normal(nu); st.set_uv(Vector2((u0 + u1) * 0.5, 0.0)); st.add_vertex(top_tip)
		st.set_normal(nu); st.set_uv(Vector2(u0, 0.35)); st.add_vertex(r_g0)
		st.set_normal(nu); st.set_uv(Vector2(u1, 0.35)); st.add_vertex(r_g1)

		# Girdle bevel quad
		var ng: Vector3 = (r_b0 - r_g1).cross(r_g0 - r_g1).normalized()
		_h._mats._emit_quad_uv(st, r_g1, r_g0, r_b0, r_b1, ng, Vector2(u1, 0.35), Vector2(u0, 0.35), Vector2(u0, 0.58), Vector2(u1, 0.58))

		# Lower tapered crystal facet
		var nl: Vector3 = (r_b0 - bot_tip).cross(r_b1 - bot_tip).normalized()
		st.set_normal(nl); st.set_uv(Vector2((u0 + u1) * 0.5, 1.0)); st.add_vertex(bot_tip)
		st.set_normal(nl); st.set_uv(Vector2(u1, 0.58)); st.add_vertex(r_b1)
		st.set_normal(nl); st.set_uv(Vector2(u0, 0.58)); st.add_vertex(r_b0)

	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	if mesh != null and mesh.get_surface_count() > 0 and mat != null:
		mesh.surface_set_material(0, mat)
	return mesh


func _build_astrolabe_ring_mesh(r_in: float, r_out: float, half_t: float, segs: int, mat: Material) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(segs):
		var a0: float = float(i) / float(segs) * TAU
		var a1: float = float(i + 1) / float(segs) * TAU
		var d0: Vector3 = Vector3(cos(a0), 0.0, sin(a0))
		var d1: Vector3 = Vector3(cos(a1), 0.0, sin(a1))
		var i0t: Vector3 = d0 * r_in + Vector3(0.0, half_t, 0.0)
		var i1t: Vector3 = d1 * r_in + Vector3(0.0, half_t, 0.0)
		var o0t: Vector3 = d0 * r_out + Vector3(0.0, half_t, 0.0)
		var o1t: Vector3 = d1 * r_out + Vector3(0.0, half_t, 0.0)
		var i0b: Vector3 = d0 * r_in - Vector3(0.0, half_t, 0.0)
		var i1b: Vector3 = d1 * r_in - Vector3(0.0, half_t, 0.0)
		var o0b: Vector3 = d0 * r_out - Vector3(0.0, half_t, 0.0)
		var o1b: Vector3 = d1 * r_out - Vector3(0.0, half_t, 0.0)
		var u0: float = float(i) / float(segs) * 4.0
		var u1: float = float(i + 1) / float(segs) * 4.0

		_h._mats._emit_quad_uv(st, i0t, o0t, o1t, i1t, Vector3.UP, Vector2(u0, 0), Vector2(u0, 1), Vector2(u1, 1), Vector2(u1, 0))
		_h._mats._emit_quad_uv(st, o0b, i0b, i1b, o1b, Vector3.DOWN, Vector2(u0, 0), Vector2(u0, 1), Vector2(u1, 1), Vector2(u1, 0))
		var n_out: Vector3 = ((d0 + d1) * 0.5).normalized()
		_h._mats._emit_quad_uv(st, o1b, o1t, o0t, o0b, n_out, Vector2(u1, 0), Vector2(u1, 1), Vector2(u0, 1), Vector2(u0, 0))
		_h._mats._emit_quad_uv(st, i0b, i0t, i1t, i1b, -n_out, Vector2(u0, 0), Vector2(u0, 1), Vector2(u1, 1), Vector2(u1, 0))

	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	if mesh != null and mesh.get_surface_count() > 0 and mat != null:
		mesh.surface_set_material(0, mat)
	return mesh


func _make_obelisk_crystal_mat() -> ShaderMaterial:
	var sh: Shader = Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

uniform vec3 base_col : source_color = vec3(0.24, 0.88, 0.98);
uniform vec3 core_col : source_color = vec3(0.84, 0.99, 1.00);
uniform vec3 rim_col : source_color = vec3(1.00, 0.88, 0.46);

void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 2.2);
	float pulse = 0.88 + 0.14 * sin(TIME * 2.6 + UV.y * 6.283);
	vec3 col = mix(core_col, base_col, fres * 0.72) + rim_col * (fres * 0.36);
	ALBEDO = col;
	ROUGHNESS = 0.12;
	METALLIC = 0.08;
	SPECULAR = 0.65;
	EMISSION = col * (1.55 * pulse + fres * 0.85);
}
"""
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = sh
	return mat


func _upgrade_r36_zone4_boss_arena() -> void:
	var z4: Node3D = _h._root.get_node_or_null("Zone4_NorthAncientRuins") as Node3D
	if z4 == null:
		return

	# A. Upgrade ObeliskFloatingCrystal -> faceted 8-sided diamond crystal + dual intersecting antique-gold astrolabe rings
	var ob: Node3D = z4.get_node_or_null("AncientRuneObelisk") as Node3D
	if ob != null:
		var rune_cyan_stone: ShaderMaterial = _h._mats.get_world_mat(
			"r36_ruins_carved_stone", Vector2(1.2, 0.4), Color(0.72, 0.86, 0.88), false, false, 0.28, Color(0.28, 0.86, 0.96)
		)
		var rune_gold_stone: ShaderMaterial = _h._mats.get_world_mat(
			"r36_ruins_carved_stone", Vector2(1.2, 0.4), Color(0.92, 0.84, 0.66), false, false, 0.28, Color(0.96, 0.78, 0.34)
		)
		for ob_ch: Node in ob.get_children():
			if ob_ch is MeshInstance3D and String(ob_ch.name).begins_with("RuneBand_"):
				var rmi_b: MeshInstance3D = ob_ch as MeshInstance3D
				var is_top_band: bool = "3.65" in String(rmi_b.name)
				rmi_b.material_override = rune_gold_stone if is_top_band else rune_cyan_stone
				rmi_b.scale = Vector3(0.96, 0.72, 0.96)

		var crystal_mat: ShaderMaterial = _make_obelisk_crystal_mat()
		var bronze_mat: ShaderMaterial = _h._mats.get_world_mat(
			"r36_ruins_carved_stone", Vector2.ONE, Color(1.28, 0.98, 0.40), false, false, 0.48, Color(0.95, 0.76, 0.28)
		)
		if _h._obelisk_crystal != null and is_instance_valid(_h._obelisk_crystal):
			_h._obelisk_crystal.material_override = null
			_h._obelisk_crystal.mesh = _build_faceted_diamond_crystal_mesh(0.35, 0.54, crystal_mat)
			_h._obelisk_crystal.position = Vector3(0.0, 5.28, 0.0)
			_h._obelisk_crystal.rotation_degrees = Vector3.ZERO
			_h._obelisk_crystal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_h._obelisk_crystal.gi_mode = GeometryInstance3D.GI_MODE_DISABLED

		_h._astrolabe_outer = MeshInstance3D.new()
		_h._astrolabe_outer.name = "ObeliskAstrolabeGlow_Outer"
		_h._astrolabe_outer.mesh = _build_astrolabe_ring_mesh(0.95, 1.09, 0.044, 28, bronze_mat)
		_h._astrolabe_outer.position = Vector3(0.0, 5.28, 0.0)
		_h._astrolabe_outer.rotation_degrees = Vector3(26.0, 0.0, 18.0)
		_h._astrolabe_outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_h._astrolabe_outer.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		ob.add_child(_h._astrolabe_outer)
		_h._mats.mark_no_batch(_h._astrolabe_outer)

		_h._astrolabe_inner = MeshInstance3D.new()
		_h._astrolabe_inner.name = "ObeliskAstrolabeGlow_Inner"
		_h._astrolabe_inner.mesh = _build_astrolabe_ring_mesh(0.68, 0.80, 0.036, 24, bronze_mat)
		_h._astrolabe_inner.position = Vector3(0.0, 5.28, 0.0)
		_h._astrolabe_inner.rotation_degrees = Vector3(-28.0, 55.0, -22.0)
		_h._astrolabe_inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_h._astrolabe_inner.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		ob.add_child(_h._astrolabe_inner)
		_h._mats.mark_no_batch(_h._astrolabe_inner)

		var shard_mesh: ArrayMesh = _build_faceted_diamond_crystal_mesh(0.09, 0.19, crystal_mat)
		for si: int in range(4):
			var ph: float = float(si) * (TAU * 0.25)
			var sh_mi: MeshInstance3D = MeshInstance3D.new()
			sh_mi.name = "ObeliskRuneShardGlow_%d" % si
			sh_mi.mesh = shard_mesh
			sh_mi.position = Vector3(cos(ph) * 1.28, 5.26, sin(ph) * 1.28)
			sh_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sh_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			ob.add_child(sh_mi)
			_h._mats.mark_no_batch(sh_mi)
			_h._rune_shards.append({"node": sh_mi, "phase": ph, "speed": 1.15, "radius": 1.28, "base_y": 5.26})

	# B. 4 Scaled 1.25x Tapered Octagonal Stone Braziers framing courtyard corners (1.15m crossed flame quads)
	var brazier_coords: Array[Vector3] = [
		Vector3(-13.5, _h.RUINS_Y, -246.0),
		Vector3( 13.5, _h.RUINS_Y, -246.0),
		Vector3(-13.5, _h.RUINS_Y, -261.0),
		Vector3( 13.5, _h.RUINS_Y, -261.0),
	]
	var brazier_stone_mat: ShaderMaterial = _h._mats.get_world_mat("r36_ruins_carved_stone", Vector2.ONE, Color(0.92, 0.90, 0.86), false, false)
	var brazier_stone_mesh: ArrayMesh = _h._build_sculpted_octagonal_brazier_mesh(brazier_stone_mat)
	var ember_mat: ShaderMaterial = _h._mats.get_world_mat("r36_ruins_carved_stone", Vector2.ONE, Color(1.52, 0.54, 0.14), false, false, 2.25, Color(1.0, 0.40, 0.08))
	var flame_shader_mat: ShaderMaterial = _h._make_r36_brazier_nova_flame_mat()
	var flame_mesh: ArrayMesh = _h._build_crossed_tapered_flame_quads_mesh(flame_shader_mat)
	var ember_poly: Array[Vector2] = []
	for ei: int in range(8):
		var ea: float = float(ei) / 8.0 * TAU
		ember_poly.append(Vector2(cos(ea) * 0.45, sin(ea) * 0.45))
	var ember_mesh: ArrayMesh = _h._foliage._build_chamfered_patch_mesh(ember_poly, -0.02, 0.10, 0.12, 0.8, ember_mat)

	_h._ruin_brazier_count = 0
	for bi: int in range(brazier_coords.size()):
		var bp: Vector3 = brazier_coords[bi]
		var br: Node3D = Node3D.new()
		br.name = "R36_RuinsBrazier_%d" % bi
		br.position = bp
		z4.add_child(br)
		var b_stone: MeshInstance3D = MeshInstance3D.new()
		b_stone.name = "BrazierStonePedestal_%d" % bi
		b_stone.mesh = brazier_stone_mesh
		b_stone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		b_stone.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		br.add_child(b_stone)
		_h._mats._register_mesh_for_batch(b_stone, true)
		_h._mats.add_world_collider_box(br, "Brazier_Col", Vector3(0.0, 0.75, 0.0), Vector3(1.34, 1.50, 1.34), 0.0, _h.LAYER_SOLID, true)

		var emb: MeshInstance3D = MeshInstance3D.new()
		emb.name = "BrazierEmberGlow_%d" % bi
		emb.mesh = ember_mesh
		emb.position = Vector3(0.0, 1.40, 0.0)
		emb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		emb.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		br.add_child(emb)
		_h._mats.mark_no_batch(emb)

		var fl: MeshInstance3D = MeshInstance3D.new()
		fl.name = "BrazierFlame_%d" % bi
		fl.mesh = flame_mesh
		fl.position = Vector3(0.0, 1.38, 0.0)
		fl.rotation_degrees.y = 45.0 * float(bi)
		fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fl.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		br.add_child(fl)
		_h._mats.mark_no_batch(fl)
		_h._flame_plumes.append({"node": fl, "base_pos": fl.position, "phase": float(bi) * 1.35})

		var bol: OmniLight3D = OmniLight3D.new()
		bol.name = "BrazierLight_%d" % bi
		bol.position = Vector3(0.0, 2.25, 0.0)
		bol.light_color = Color("#FFA244")
		bol.light_energy = 2.45
		bol.omni_range = 12.0
		bol.omni_attenuation = 1.25
		bol.shadow_enabled = false
		br.add_child(bol)
		_h._register_light(bol, true, 0.14, float(bi) * 1.4)
		_h._record_audit("ruin_brazier_%d" % bi, "prop", bp, Vector3(1.34, 1.55, 1.34), _h.RUINS_Y, br)
		_h._ruin_brazier_count += 1

	# C. 4 Broken Fallen Column Drums strictly outside patrol/combat lanes
	var drum_specs: Array[Array] = [
		[Vector3(-19.2, _h.RUINS_Y, -249.8), 26.0],
		[Vector3( 19.0, _h.RUINS_Y, -255.2), -34.0],
		[Vector3(-17.8, _h.RUINS_Y, -264.5), 62.0],
		[Vector3( 17.8, _h.RUINS_Y, -264.5), -58.0],
	]
	_h._fallen_column_count = 0
	for di: int in range(drum_specs.size()):
		var ds: Array = drum_specs[di]
		var dp: Vector3 = ds[0] as Vector3
		var dyaw: float = float(ds[1])
		var fn_node: Node3D = Node3D.new()
		fn_node.name = "R36_FallenColumnDrum_%d" % di
		fn_node.position = dp
		fn_node.rotation_degrees.y = dyaw
		z4.add_child(fn_node)
		_h._mats.add_solid_prop_box(fn_node, "DrumBody", Vector3(0.0, 0.34, 0.0), Vector3(1.56, 0.72, 0.78), Vector3(0.0, 0.0, 4.0), "r36_ruins_carved_stone", 2.0, Color(0.92, 0.90, 0.85), _h.LAYER_SOLID, true)
		_h._mats.add_solid_prop_box(fn_node, "DrumChip", Vector3(0.98, 0.27, 0.16), Vector3(0.52, 0.54, 0.56), Vector3(6.0, 22.0, -8.0), "r36_ruins_carved_stone", 1.8, Color(0.88, 0.87, 0.83), _h.LAYER_SOLID, true)
		_h._record_audit("ruin_fallen_drum_%d" % di, "prop", dp, Vector3(1.80, 0.75, 0.90), _h.RUINS_Y, fn_node)
		_h._fallen_column_count += 1

	# D. Carved Stone Floor Inlays & Obelisk Sun-Ring (disjoint XZ from ObeliskDais1 & +0.022m above RUINS_Y!)
	var inlay_mat: ShaderMaterial = _h._mats.get_world_mat("r36_ruins_carved_stone", Vector2.ONE, Color(0.95, 0.93, 0.88), false, false)
	var rmi: MeshInstance3D = MeshInstance3D.new()
	rmi.name = "R36_RuinsInlaySlab_Ring"
	rmi.mesh = _h._foliage._build_chamfered_annulus_ring_mesh(
		Vector2(0.0, -254.0), 2.65, 3.55,
		_h.RUINS_Y + _h.R36_PATCH_BOT_OFF, _h.RUINS_Y + _h.R36_PATCH_TOP_OFF, 0.14, 8, 2.8, inlay_mat
	)
	rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rmi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	z4.add_child(rmi)
	_h._mats._register_mesh_for_batch(rmi, true)

	for sgn_i: float in [-1.0, 1.0]:
		var ipoly: Array[Vector2] = [Vector2(sgn_i * 4.7, -236.4), Vector2(sgn_i * 3.85, -236.4), Vector2(sgn_i * 3.85, -249.6), Vector2(sgn_i * 4.7, -249.6)]
		if sgn_i > 0.0:
			ipoly = [Vector2(sgn_i * 3.85, -236.4), Vector2(sgn_i * 4.7, -236.4), Vector2(sgn_i * 4.7, -249.6), Vector2(sgn_i * 3.85, -249.6)]
		var imi: MeshInstance3D = MeshInstance3D.new()
		imi.name = "R36_RuinsInlaySlab_Avenue_%d" % int(sgn_i + 2.0)
		imi.mesh = _h._foliage._build_chamfered_patch_mesh(ipoly, _h.RUINS_Y + _h.R36_PATCH_BOT_OFF, _h.RUINS_Y + _h.R36_PATCH_TOP_OFF, 0.14, 3.0, inlay_mat)
		imi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		imi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		z4.add_child(imi)
		_h._mats._register_mesh_for_batch(imi, true)

	# Flat green floor patches under columns & braziers cleanly removed per visual audit (#18)
	_h._ruin_moss_count = 0

	# F. 6 Tattered Ancient Wind-Banners framing the Boss arena perimeter
	var banner_spots: Array[Array] = [
		[Vector3(-18.2, _h.RUINS_Y, -240.0), 25.0, "teal_festival"],
		[Vector3( 18.2, _h.RUINS_Y, -240.0), -25.0, "teal_festival"],
		[Vector3(-18.2, _h.RUINS_Y, -266.8), 15.0, "crimson_guild"],
		[Vector3( 18.2, _h.RUINS_Y, -266.8), -15.0, "crimson_guild"],
		[Vector3( -8.2, _h.RUINS_Y, -242.6), 0.0, "teal_festival"],
		[Vector3(  8.2, _h.RUINS_Y, -242.6), 0.0, "teal_festival"],
	]
	for bni: int in range(banner_spots.size()):
		var bsp: Array = banner_spots[bni]
		var bp_pos: Vector3 = bsp[0] as Vector3
		var byaw: float = float(bsp[1])
		var btex: String = str(bsp[2])
		var bpost: Node3D = Node3D.new()
		bpost.name = "R36_RuinBannerPost_%d" % bni
		bpost.position = bp_pos
		bpost.rotation_degrees.y = byaw
		z4.add_child(bpost)
		_h._mats.add_solid_cylinder(bpost, "BannerPole", Vector3(0.0, 0.0, 0.0), 0.09, 3.90, "timber_beam_dark", 8, 2.0, Color(0.88, 0.85, 0.80), _h.LAYER_SOLID, true)
		_h._mats.add_solid_prop_box(bpost, "BannerArm", Vector3(0.0, 3.74, 0.15), Vector3(0.12, 0.10, 0.32), Vector3.ZERO, "timber_beam_dark", 1.5, Color.WHITE, _h.LAYER_SOLID, true)
		var c0: int = bpost.get_child_count()
		_Kit30.add_pennant_banner(bpost, _h._mats, "RuinBanner_%d" % bni, Vector3(0.0, 1.72, 0.30), 0.78, 1.92, 0.0, btex, true)
		for ci: int in range(c0, bpost.get_child_count()):
			_h._rename_child_meshes_prefix(bpost.get_child(ci), "Banner_")
		_h._record_audit("ruin_banner_post_%d" % bni, "prop", bp_pos, Vector3(0.45, 3.85, 0.45), _h.RUINS_Y, bpost)


# ---------------------------------------------------------------------------
# 5. Northern Skyline Framing: Sculpted Rocky Ridge Outcrops & Cypress/Pines
# ---------------------------------------------------------------------------
