extends RefCounted

## Crown District In-Place Interiors (Windbell Chapel & Mayor Manor).

const BuildingKit = preload("res://core/world/building_kit_r33.gd")
const MidBuilder = preload("res://core/world/mid_interiors_builder.gd")
const Prop3DLib = preload("res://core/world/prop_3d_library.gd")

const LAYER_WALKABLE: int = 1
const LAYER_SOLID: int = 2
const LAYER_GUARDRAIL: int = 32

static func build_windbell_chapel(host: Node) -> void:
	var bid: String = "windbell_chapel"
	var bc: Dictionary = host._get_contract_building(bid)
	var center: Vector3 = host._vec3_from_var(bc.get("center", [0.0, 24.0, -7.5]), Vector3(0.0, 24.0, -7.5))
	var face_xz: Vector2 = host._vec2_from_var(bc.get("face_target_xz", [0.0, 20.0]), Vector2(0.0, 20.0))
	var sz: Vector3 = host._vec3_from_var(bc.get("size", [24.0, 10.0, 18.0]), Vector3(24.0, 10.0, 18.0))

	var wall_tex: String = str(bc.get("wall_tex", "curb_stone"))
	var lower_wall_tex: String = str(bc.get("lower_wall_tex", "curb_stone"))
	var facade_style: String = str(bc.get("facade_style", "chapel"))
	var ext_stair_side: String = str(bc.get("ext_stair_side", ""))
	var plinth_tex: String = str(bc.get("plinth_tex", "stone_foundation"))
	var roof_tex: String = str(bc.get("roof_tex", "roof_slate_blue"))
	var floor_tex: String = str(bc.get("floor_tex", "plaza_flagstone"))
	var floor_2f_tex: String = str(bc.get("floor_2f_tex", "wood_planks_oak"))
	var win_tex: String = "stained_glass_chapel"

	var windows: Array[Dictionary] = [
		{"wall": "west",  "offset": -4.2, "y": 2.65, "w": 1.6, "h": 2.7, "tex": win_tex},
		{"wall": "west",  "offset": -0.6, "y": 2.65, "w": 1.6, "h": 2.7, "tex": win_tex},
		{"wall": "west",  "offset":  3.0, "y": 2.65, "w": 1.6, "h": 2.7, "tex": win_tex},
		{"wall": "west",  "offset": -4.2, "y": 7.45, "w": 1.6, "h": 2.5, "tex": win_tex},
		{"wall": "west",  "offset": -0.6, "y": 7.45, "w": 1.6, "h": 2.5, "tex": win_tex},
		{"wall": "west",  "offset":  3.0, "y": 7.45, "w": 1.6, "h": 2.5, "tex": win_tex},
		{"wall": "east",  "offset": -4.2, "y": 2.65, "w": 1.6, "h": 2.7, "tex": win_tex},
		{"wall": "east",  "offset": -0.6, "y": 2.65, "w": 1.6, "h": 2.7, "tex": win_tex},
		{"wall": "east",  "offset": -4.2, "y": 7.45, "w": 1.6, "h": 2.5, "tex": win_tex},
		{"wall": "east",  "offset": -0.6, "y": 7.45, "w": 1.6, "h": 2.5, "tex": win_tex},
		{"wall": "north", "offset": -6.0, "y": 2.70, "w": 1.8, "h": 2.7, "tex": win_tex},
		{"wall": "north", "offset":  6.0, "y": 2.70, "w": 1.8, "h": 2.7, "tex": win_tex},
		{"wall": "north", "offset": -6.2, "y": 7.55, "w": 1.8, "h": 2.4, "tex": win_tex},
		{"wall": "north", "offset":  0.0, "y": 7.65, "w": 3.2, "h": 3.2, "tex": win_tex},
		{"wall": "north", "offset":  6.2, "y": 7.55, "w": 1.8, "h": 2.4, "tex": win_tex},
		{"wall": "south", "offset": -5.8, "y": 2.65, "w": 1.8, "h": 2.5, "tex": win_tex},
		{"wall": "south", "offset":  5.8, "y": 2.65, "w": 1.8, "h": 2.5, "tex": win_tex},
		{"wall": "south", "offset": -5.8, "y": 7.45, "w": 2.0, "h": 2.4, "tex": win_tex},
		{"wall": "south", "offset":  0.0, "y": 7.45, "w": 2.2, "h": 2.4, "tex": win_tex},
		{"wall": "south", "offset":  5.8, "y": 7.45, "w": 2.0, "h": 2.4, "tex": win_tex},
	]

	var stair_open_rect: Rect2 = Rect2(1.91, 3.48, 7.78, 2.64)
	var atrium_rect: Rect2 = Rect2(-5.2, -4.4, 10.4, 6.4)

	var bld: Dictionary = BuildingKit.build_in_place_building(host._world_parent, host._mats, {
		"id": bid,
		"name_zh": str(bc.get("name_zh", "晨风大圣堂")),
		"center": center,
		"face_target_xz": face_xz,
		"size": sz,
		"plinth_y": float(bc.get("plinth_y", 0.20)),
		"has_basement_cutout": false,
		"has_rooftop_garden": false,
		"floors": [
			{"idx": 0, "code": "1F", "label_zh": "1F 彩窗礼拜中殿圣坛", "y_local": 0.0, "ceil_h": 4.8},
			{"idx": 1, "code": "2F", "label_zh": "2F 管风琴合唱回廊",   "y_local": 4.8, "ceil_h": 5.2},
		],
		"wall_tex": wall_tex,
		"lower_wall_tex": lower_wall_tex,
		"facade_style": facade_style,
		"ext_stair_side": ext_stair_side,
		"plinth_tex": plinth_tex,
		"roof_tex": roof_tex,
		"floor_tex": floor_tex,
		"floor_2f_tex": floor_2f_tex,
		"roof_rafter_tex": "timber_beam_dark",
		"window_tex": win_tex,
		"door_style": str(bc.get("door_style", "cathedral")),
		"door_width": float(bc.get("door_width", 3.2)),
		"door_height": float(bc.get("door_height", 3.6)),
		"door_x": 0.0,
		"sign_kind": "chapel",
		"has_chimney": false,
		"has_dormers": false,
		"windows": windows,
		"stair_openings": [{"floor_idx": 1, "rect_xz": stair_open_rect}],
		"atrium_rect_xz": atrium_rect,
	})

	BuildingKit.apply_building_facade_craft(bld, host._mats, facade_style)

	# Carved Stone Choir Staircase (East-South wing): 1F -> 2F (+4.8m)
	BuildingKit.add_interior_staircase(
		bld, host._mats, "ChapelChoirStair_1F_2F", 0, 1,
		Vector3(9.6, 0.0, 4.8), Vector3(2.0, 4.8, 4.8),
		2.2, 20, "curb_stone", "stone_foundation"
	)
	host._record_audit(bld, 0, "chapel_stair_1f_2f", "圣歌回廊石阶", Vector3(5.8, 0.0, 4.8), Vector3(7.6, 4.8, 2.2), "stair")

	host._add_atrium_guardrails(bld, 1, "ChapelAtriumRail", atrium_rect, "curb_stone")
	host._add_stair_well_guardrails(bld, 1, "ChapelStairRail", stair_open_rect, "west", "curb_stone")

	# -----------------------------------------------------------------------
	# 1F (y = 0.0m): Crimson Nave Carpet, 8 Stone Columns + Windbells, Braziers, Candelabras, Pews, Altar
	# -----------------------------------------------------------------------
	BuildingKit.add_floor_rug(bld, host._mats, 0, "ChapelNaveCarpet", Vector3(0.0, 0.0, 2.02), Vector2(2.6, 10.65), 0.0, Color(0.72, 0.14, 0.16))
	BuildingKit.add_floor_rug(bld, host._mats, 0, "ChapelSanctuaryCarpet", Vector3(0.0, 0.0, -5.0), Vector2(8.4, 3.0), 0.0, Color(0.72, 0.14, 0.16))

	var col_zs: Array[float] = [-4.0, -2.0, -0.2, 1.6]
	var bell_idx: int = 0
	for side_s in [-1.0, 1.0]:
		for cz in col_zs:
			var cx: float = side_s * 4.75
			var col_name: String = "ChapelCol_%s_%d" % ["W" if side_s < 0.0 else "E", bell_idx]
			host._add_split_column(bld, 0, col_name, Vector3(cx, 0.0, cz), 9.40, 0.34, "curb_stone", "stone_foundation", Color(0.95, 0.92, 0.88))
			_build_chapel_pillar_windbell(host, bld, 0, col_name + "_Bell", Vector3(cx, 0.0, cz), -side_s, bell_idx)
			bell_idx += 1

	# Freestanding Nave Brass Braziers & Tall Floor Candelabras (all CylinderShape3D collided, clear of stair walk lines!)
	for side_s in [-1.0, 1.0]:
		var bx: float = side_s * 4.75
		_add_chapel_floor_brazier(host, bld, 0, "ChapelBrazier_%s" % ("W" if side_s < 0.0 else "E"), Vector3(bx, 0.0, -5.8))
		_add_chapel_floor_candelabra(host, bld, 0, "ChapelFloorCand_%s" % ("W" if side_s < 0.0 else "E"), Vector3(side_s * 2.55, 0.0, 7.35))

	var pew_zs: Array[float] = [-2.20, -0.80, 0.60, 2.00]
	for pi in range(pew_zs.size()):
		var pz: float = pew_zs[pi]
		_build_oak_pew(host, bld, 0, "ChapelPew_L_%d" % pi, Vector3(-2.85, 0.0, pz), 2.36)
		_build_oak_pew(host, bld, 0, "ChapelPew_R_%d" % pi, Vector3( 2.85, 0.0, pz), 2.36)
	host._record_audit(bld, 0, "chapel_pews", "圣堂橡木祷告长椅阵", Vector3(0.0, 0.0, -0.1), Vector3(8.2, 1.04, 4.8))

	_build_chapel_sanctuary(host, bld, 0)
	host._record_audit(bld, 0, "chapel_sanctuary_altar", "圣坛高台与金圣爵祭坛", Vector3(0.0, 0.0, -6.9), Vector3(7.6, 2.4, 3.3), "hero_prop")

	BuildingKit.add_floor_wall_sconce(bld, host._mats, 0, "north", "ChapelSconce1F_NL", Vector3(-4.2, 2.85, -8.58), 0.0, 2.0, 14.0)
	BuildingKit.add_floor_wall_sconce(bld, host._mats, 0, "north", "ChapelSconce1F_NR", Vector3( 4.2, 2.85, -8.58), 0.0, 2.0, 14.0)
	BuildingKit.add_floor_wall_sconce(bld, host._mats, 0, "west",  "ChapelSconce1F_WS", Vector3(-11.58, 2.85, 5.2), 90.0, 1.8, 13.0)
	BuildingKit.add_floor_wall_sconce(bld, host._mats, 0, "south", "ChapelSconce1F_SW", Vector3(-3.3, 2.85, 8.58), 180.0, 1.8, 13.0)
	BuildingKit.add_floor_wall_sconce(bld, host._mats, 0, "south", "ChapelSconce1F_SE", Vector3( 3.3, 2.85, 8.58), 180.0, 1.8, 13.0)
	BuildingKit.add_pennant_banner(bld, host._mats, "north", "ChapelBanner_NL", Vector3(-8.4, 2.55, -8.56), 0.90, 1.85, 0.0, "teal_gold")
	BuildingKit.add_pennant_banner(bld, host._mats, "north", "ChapelBanner_NR", Vector3( 8.4, 2.55, -8.56), 0.90, 1.85, 0.0, "teal_gold")
	BuildingKit.add_ceiling_chandelier(bld, host._mats, "ChapelChandelier_NaveC", Vector3(0.0, 9.96, -0.8), 2.5, 1.25, 2.7, 20.0)
	BuildingKit.add_ceiling_chandelier(bld, host._mats, "ChapelChandelier_Sanctuary", Vector3(0.0, 9.96, -5.8), 2.3, 1.05, 2.4, 17.0)
	BuildingKit.add_ceiling_chandelier(bld, host._mats, "ChapelChandelier_South", Vector3(0.0, 9.96, 4.4), 1.9, 1.00, 2.2, 16.0)

	# -----------------------------------------------------------------------
	# 2F (y = +4.8m): Split-Tower Pipe Organ flanking Translucent Rose Window, Choir Gallery
	# -----------------------------------------------------------------------
	BuildingKit.add_floor_rug(bld, host._mats, 1, "ChapelChoirCarpet", Vector3(0.0, 4.8, -6.5), Vector2(10.8, 3.8), 0.0, Color(0.68, 0.16, 0.18))
	_build_chapel_pipe_organ(host, bld, 1, Vector3(0.0, 4.8, -7.75))
	host._record_audit(bld, 1, "chapel_brass_pipe_organ", "大圣堂双塔金铜管风琴", Vector3(0.0, 4.8, -7.75), Vector3(7.6, 4.15, 1.2), "hero_prop")

	for side_x in [-7.6, 7.6]:
		for z_m in [-1.8, 0.2]:
			_build_choir_music_stand(host, bld, 1, "ChoirStand_%s_%d" % ["W" if side_x < 0.0 else "E", int(absf(z_m) * 10.0)], Vector3(side_x, 4.8, z_m), -90.0 if side_x > 0.0 else 90.0)
	_build_chapel_chime_rack(host, bld, 1, Vector3(-8.2, 4.8, -6.2), 20.0)
	host._record_audit(bld, 1, "chapel_chime_rack", "圣歌铜钟鸣架", Vector3(-8.2, 4.8, -6.2), Vector3(1.8, 2.1, 0.5))

	BuildingKit.add_floor_wall_sconce(bld, host._mats, 1, "north", "ChapelSconce2F_NL", Vector3(-4.6, 7.45, -8.58), 0.0, 1.9, 14.0)
	BuildingKit.add_floor_wall_sconce(bld, host._mats, 1, "north", "ChapelSconce2F_NR", Vector3( 4.6, 7.45, -8.58), 0.0, 1.9, 14.0)
	BuildingKit.add_pennant_banner(bld, host._mats, "north", "ChapelBanner2F_NW", Vector3(-8.8, 7.40, -8.56), 0.85, 1.65, 0.0, "crimson_gold")
	BuildingKit.add_pennant_banner(bld, host._mats, "north", "ChapelBanner2F_NE", Vector3( 8.8, 7.40, -8.56), 0.85, 1.65, 0.0, "crimson_gold")

	# Ornate Circular Translucent Stained-Glass Rose Windows on 2F North & South Gables (>= 0.06m clear of jambs -> 0 ZF2)
	var fg1: Node3D = host._floor_group(bld, 1)
	if fg1 != null:
		_build_chapel_rose_window(host, fg1, "ChapelRoseWindow_N", Vector3(0.0, 7.65, -8.60), 1.40, 0.0)
	var south_2f_parent: Node3D = BuildingKit.get_wall_parent(bld, "south", 1)
	if south_2f_parent != null:
		_build_chapel_rose_window(host, south_2f_parent, "ChapelRoseWindow_S", Vector3(0.0, 7.45, 8.60), 0.94, 180.0)

	# -----------------------------------------------------------------------
	# NPCs & Interactive Anchors (World Positions via bld["local_to_world"])
	# -----------------------------------------------------------------------
	host._add_npc(bld, 0, "clara", "修女 克拉拉", "clara", Vector3(-2.1, 0.0, -4.45), 16.0, "cathedral_blessing", [
		"愿晨风与金铃的祈愿伴随你的旅途。每一根圣殿石柱上的铜铃，都会替出海人与远行客鸣响平安。",
		"圣坛前已备好圣水与烛光，若你需要晨风赐福恢复气力，请随时上前祈祷。"
	])
	host._add_npc(bld, 0, "chapel_pilgrim_a", "祈祷旅人 玛莎", "villager_f", Vector3(-1.42, 0.0, -0.8), 165.0, "", [
		"每当清晨太阳升起，通透彩绘玻璃窗外的阳光正好落在大殿的石柱风铃上，还能隐约望见窗外转动的巨风车。",
		"等会儿二楼管风琴奏响时，整个海港都能隐约听见大圣堂的和弦呢。"
	])
	host._add_npc(bld, 0, "chapel_pilgrim_b", "朝圣骑士 洛伦", "patron_a", Vector3(1.42, 0.0, 0.6), -165.0, "", [
		"沿着东南侧的石阶上去，就是大圣堂的圣歌回廊，能一次俯瞰整座礼拜中殿与圣坛。",
		"铜管风琴巧妙地分列在玫瑰彩窗两侧，丝毫不会遮挡天光。"
	])
	host._add_npc(bld, 1, "chapel_cantor", "圣歌领唱 塞巴斯蒂安", "bard", Vector3(1.85, 4.8, -5.5), -18.0, "", [
		"欢迎来到二楼圣歌回廊！这座双塔铜管风琴共有四十八组共鸣音管，与透明玫瑰彩窗并立北墙。",
		"每逢庆典，唱诗班就站在这两侧谱架前齐声咏唱《晨风颂》。"
	])

	host._add_interact(bld, 0, "chapel_blessing_altar", "晨风圣坛祈福", "cathedral_blessing", "cathedral_blessing", Vector3(0.0, 0.0, -4.55), 2.7, [
		"金色圣爵在烛影下泛着微光，虔诚祈祷可获得大圣堂的晨风祝福。"
	])
	host._add_interact(bld, 1, "chapel_organ_console", "大圣堂铜管风琴键台", "guild_lore", "", Vector3(0.0, 4.8, -6.3), 2.4, [
		"象牙键与黄铜音栓擦拭得一尘不染，仰头可见巨型玫瑰彩窗把天光与山岚洒满琴台。"
	])

	host._register_building(bld)


static func _add_chapel_floor_brazier(host: Node, bld: Dictionary, floor_idx: int, bname: String, local_base: Vector3) -> void:
	var fg: Node3D = host._floor_group(bld, floor_idx)
	if fg == null:
		return
	var root: Node3D = Node3D.new()
	root.name = bname
	root.position = local_base
	fg.add_child(root)
	host._mats.mark_no_batch(root)

	var stone_m: Material = host._mats.get_world_mat("curb_stone", Vector2.ONE, Color(0.94, 0.91, 0.86))
	var brass_m: StandardMaterial3D = host._make_std_mat(Color(0.86, 0.68, 0.26), 0.26, 0.88)
	var ember_m: StandardMaterial3D = host._make_std_mat(Color(1.0, 0.62, 0.24), 0.35, 0.0, Color(1.0, 0.56, 0.18), 2.2)

	host._add_local_cyl(root, "PedestalBase", Vector3(0.0, 0.12, 0.0), 0.40, 0.24, stone_m, 0.32)
	host._add_local_cyl(root, "PedestalStem", Vector3(0.0, 0.50, 0.0), 0.20, 0.52, stone_m, 0.18)
	host._add_local_cyl(root, "BrassBowl", Vector3(0.0, 0.88, 0.0), 0.22, 0.24, brass_m, 0.38)
	host._add_local_cyl(root, "EmberGlow", Vector3(0.0, 1.00, 0.0), 0.26, 0.10, ember_m, 0.12)

	var ol: OmniLight3D = OmniLight3D.new()
	ol.name = bname + "_Omni"
	ol.position = local_base + Vector3(0.0, 1.35, 0.0)
	ol.light_color = Color("#FFAA58")
	ol.light_energy = 1.65
	ol.omni_range = 8.5
	ol.shadow_enabled = false
	ol.visible = false
	fg.add_child(ol)
	(bld["all_lights"] as Array).append(ol)
	(bld["flicker_lights"] as Array).append({"light": ol, "base": 1.65, "phase": local_base.x * 0.9})

	BuildingKit.add_cyl_furniture_col(bld, bname + "_CylCol", local_base + Vector3(0.0, 0.58, 0.0), 0.42, 1.16, BuildingKit.LAYER_SOLID)
	host._record_audit(bld, floor_idx, bname.to_lower(), "圣坛黄铜祈愿火盆", local_base, Vector3(0.84, 1.12, 0.84))


static func _add_chapel_floor_candelabra(host: Node, bld: Dictionary, floor_idx: int, cname: String, local_base: Vector3) -> void:
	var fg: Node3D = host._floor_group(bld, floor_idx)
	if fg == null:
		return
	var root: Node3D = Node3D.new()
	root.name = cname
	root.position = local_base
	fg.add_child(root)
	host._mats.mark_no_batch(root)

	var brass_m: StandardMaterial3D = host._make_std_mat(Color(0.90, 0.72, 0.28), 0.24, 0.90)
	var wax_m: StandardMaterial3D = host._make_std_mat(Color(0.98, 0.94, 0.84), 0.62)
	var flame_m: StandardMaterial3D = host._make_std_mat(Color(1.0, 0.86, 0.46), 0.25, 0.0, Color(1.0, 0.78, 0.34), 2.1)

	host._add_local_cyl(root, "Foot", Vector3(0.0, 0.09, 0.0), 0.32, 0.18, brass_m, 0.16)
	host._add_local_cyl(root, "Shaft", Vector3(0.0, 0.72, 0.0), 0.06, 1.08, brass_m, 0.045)
	host._add_local_box(root, "CrossArm", Vector3(0.0, 1.28, 0.0), Vector3(0.62, 0.06, 0.06), brass_m)
	for ax in [-0.26, 0.0, 0.26]:
		host._add_local_cyl(root, "Cup_%.2f" % ax, Vector3(ax, 1.33, 0.0), 0.055, 0.05, brass_m)
		host._add_local_cyl(root, "Wax_%.2f" % ax, Vector3(ax, 1.44, 0.0), 0.032, 0.18, wax_m)
		host._add_local_cyl(root, "Flame_%.2f" % ax, Vector3(ax, 1.56, 0.0), 0.024, 0.06, flame_m, 0.006)

	BuildingKit.add_cyl_furniture_col(bld, cname + "_CylCol", local_base + Vector3(0.0, 0.78, 0.0), 0.36, 1.56, BuildingKit.LAYER_SOLID)
	host._record_audit(bld, floor_idx, cname.to_lower(), "圣堂立式金铜烛台", local_base, Vector3(0.72, 1.56, 0.72))


static func _build_chapel_pillar_windbell(host: Node, 
	bld: Dictionary,
	floor_idx: int,
	bname: String,
	col_base: Vector3,
	inward_x_sign: float,
	bell_idx: int
) -> void:
	var fg: Node3D = host._floor_group(bld, floor_idx)
	if fg == null:
		return
	var root: Node3D = Node3D.new()
	root.name = bname
	root.position = col_base + Vector3(0.0, 3.45, 0.0)
	fg.add_child(root)
	host._mats.mark_no_batch(root)

	var iron_m: StandardMaterial3D = host._make_std_mat(Color(0.24, 0.25, 0.28), 0.48, 0.78)
	var brass_m: StandardMaterial3D = host._make_std_mat(Color(0.88, 0.70, 0.28), 0.24, 0.88)
	var tag_m: StandardMaterial3D = host._make_std_mat(Color(0.82, 0.24, 0.20), 0.58, 0.05)

	host._add_local_cyl(root, "PillarBand", Vector3(0.0, 0.0, 0.0), 0.37, 0.14, iron_m)
	host._add_local_box(root, "BoltPlate", Vector3(inward_x_sign * 0.34, 0.0, 0.0), Vector3(0.08, 0.24, 0.16), iron_m)
	host._add_local_box(root, "ArmTop", Vector3(inward_x_sign * 0.56, 0.04, 0.0), Vector3(0.48, 0.06, 0.07), iron_m)
	host._add_local_box(root, "BraceDiag", Vector3(inward_x_sign * 0.48, -0.10, 0.0), Vector3(0.38, 0.05, 0.05), iron_m, Vector3(0.0, 0.0, -inward_x_sign * 34.0))

	var pivot: Node3D = Node3D.new()
	pivot.name = "SwingPivot"
	pivot.position = Vector3(inward_x_sign * 0.76, 0.02, 0.0)
	root.add_child(pivot)
	host._mats.mark_no_batch(pivot)

	host._add_local_cyl(pivot, "HookChain", Vector3(0.0, -0.10, 0.0), 0.018, 0.20, brass_m)
	host._add_local_cyl(pivot, "BellDome", Vector3(0.0, -0.32, 0.0), 0.17, 0.28, brass_m, 0.08)
	host._add_local_cyl(pivot, "BellLip", Vector3(0.0, -0.455, 0.0), 0.19, 0.07, brass_m, 0.17)
	host._add_local_cyl(pivot, "ClapperCord", Vector3(0.0, -0.56, 0.0), 0.015, 0.20, iron_m)
	host._add_local_box(pivot, "WishTag", Vector3(0.0, -0.74, 0.0), Vector3(0.11, 0.22, 0.02), tag_m)

	host._sway_bells.append({
		"pivot": pivot,
		"speed": 1.65 + float(bell_idx % 4) * 0.18,
		"phase": float(bell_idx) * 0.85,
		"amp": 0.082,
	})


static func _build_oak_pew(host: Node, bld: Dictionary, floor_idx: int, pname: String, local_base: Vector3, width: float) -> void:
	BuildingKit.add_floor_prop_box(bld, host._mats, floor_idx, pname + "_Seat", local_base + Vector3(0.0, 0.44, 0.0), Vector3(width - 0.10, 0.08, 0.44), "wood_oak_furniture", 1.4, Color(0.90, 0.80, 0.70), 0.0, false)
	BuildingKit.add_floor_prop_box(bld, host._mats, floor_idx, pname + "_Back", local_base + Vector3(0.0, 0.77, 0.235), Vector3(width - 0.10, 0.64, 0.07), "wood_oak_furniture", 1.4, Color(0.86, 0.76, 0.66), 0.0, false)
	for sx in [-width * 0.47, width * 0.47]:
		BuildingKit.add_floor_prop_box(bld, host._mats, floor_idx, pname + "_Side", local_base + Vector3(sx, 0.50, 0.02), Vector3(0.10, 1.00, 0.54), "timber_beam_dark", 1.2, Color.WHITE, 0.0, false)
	var sb: StaticBody3D = host._solid_body(bld)
	if sb != null:
		BuildingKit._add_col_shape(sb, pname + "_Col", local_base + Vector3(0.0, 0.52, 0.02), Vector3(width, 1.04, 0.56), Vector3.ZERO)


static func _build_chapel_sanctuary(host: Node, bld: Dictionary, floor_idx: int) -> void:
	var fg: Node3D = host._floor_group(bld, floor_idx)
	if fg == null:
		return
	BuildingKit.add_floor_prop_box(bld, host._mats, floor_idx, "SanctuaryAltarStep1", Vector3(0.0, 0.12, -6.55), Vector3(7.6, 0.24, 3.3), "curb_stone", 1.8, Color(0.95, 0.92, 0.88), 0.0, true, BuildingKit.LAYER_WALKABLE)
	BuildingKit.add_floor_prop_box(bld, host._mats, floor_idx, "SanctuaryAltarStep2", Vector3(0.0, 0.34, -6.95), Vector3(5.8, 0.20, 2.3), "plaza_flagstone", 1.6, Color(0.98, 0.94, 0.88), 0.0, true, BuildingKit.LAYER_WALKABLE)

	BuildingKit.add_floor_prop_box(bld, host._mats, floor_idx, "ChapelAltarBase", Vector3(0.0, 0.94, -7.15), Vector3(2.8, 1.00, 1.05), "curb_stone", 1.4, Color(0.98, 0.95, 0.90), 0.0, true, BuildingKit.LAYER_SOLID)
	BuildingKit.add_floor_prop_box(bld, host._mats, floor_idx, "ChapelAltarCloth", Vector3(0.0, 1.45, -7.15), Vector3(2.90, 0.06, 1.15), "rug_crimson_gold", 1.2, Color(0.78, 0.16, 0.18), 0.0, false)
	BuildingKit.add_floor_prop_box(bld, host._mats, floor_idx, "SanctuaryReredos", Vector3(0.0, 2.25, -8.32), Vector3(4.6, 3.65, 0.42), "stone_foundation", 1.8, Color(0.92, 0.88, 0.82), 0.0, true, BuildingKit.LAYER_SOLID)

	var gold_m: StandardMaterial3D = host._make_std_mat(Color(0.92, 0.74, 0.28), 0.22, 0.90)
	var flame_m: StandardMaterial3D = host._make_std_mat(Color(1.0, 0.86, 0.46), 0.25, 0.0, Color(1.0, 0.80, 0.36), 2.2)

	var chalice_root: Node3D = Node3D.new()
	chalice_root.name = "ChapelGoldenChalice"
	chalice_root.position = Vector3(0.0, 1.47, -7.08)
	fg.add_child(chalice_root)
	host._mats.mark_no_batch(chalice_root)
	host._add_local_cyl(chalice_root, "Foot", Vector3(0.0, 0.03, 0.0), 0.10, 0.06, gold_m, 0.05)
	host._add_local_cyl(chalice_root, "Stem", Vector3(0.0, 0.11, 0.0), 0.035, 0.12, gold_m)
	host._add_local_cyl(chalice_root, "Cup", Vector3(0.0, 0.24, 0.0), 0.055, 0.14, gold_m, 0.13)

	var wax_m: StandardMaterial3D = host._make_std_mat(Color(0.98, 0.94, 0.84), 0.65)
	for cx in [-1.05, 1.05]:
		var cand: Node3D = Node3D.new()
		cand.name = "AltarCandelabra_%s" % ("L" if cx < 0.0 else "R")
		cand.position = Vector3(cx, 1.47, -7.12)
		fg.add_child(cand)
		host._mats.mark_no_batch(cand)
		host._add_local_cyl(cand, "Base", Vector3(0.0, 0.025, 0.0), 0.12, 0.05, gold_m, 0.07)
		host._add_local_cyl(cand, "Stem", Vector3(0.0, 0.13, 0.0), 0.03, 0.16, gold_m)
		host._add_local_box(cand, "CrossArm", Vector3(0.0, 0.22, 0.0), Vector3(0.32, 0.035, 0.035), gold_m)
		for ax in [-0.13, 0.0, 0.13]:
			host._add_local_cyl(cand, "Wax", Vector3(ax, 0.27, 0.0), 0.024, 0.08, wax_m)
			host._add_local_cyl(cand, "Flame", Vector3(ax, 0.33, 0.0), 0.020, 0.045, flame_m, 0.005)

	BuildingKit.add_floor_prop_box(bld, host._mats, floor_idx, "ReredosCrestV", Vector3(0.0, 3.05, -8.06), Vector3(0.24, 1.35, 0.14), "bounty_board_parchment", 1.0, Color(0.96, 0.78, 0.30), 0.0, false, BuildingKit.LAYER_SOLID, 0.35)
	BuildingKit.add_floor_prop_box(bld, host._mats, floor_idx, "ReredosCrestH", Vector3(0.0, 3.28, -8.02), Vector3(0.88, 0.22, 0.14), "bounty_board_parchment", 1.0, Color(0.96, 0.78, 0.30), 0.0, false, BuildingKit.LAYER_SOLID, 0.35)

	var altar_light: OmniLight3D = OmniLight3D.new()
	altar_light.name = "SanctuaryGlow"
	altar_light.position = Vector3(0.0, 2.35, -6.5)
	altar_light.light_color = Color(1.0, 0.86, 0.56)
	altar_light.light_energy = 2.1
	altar_light.omni_range = 10.0
	altar_light.shadow_enabled = false
	altar_light.visible = false
	fg.add_child(altar_light)
	(bld["all_lights"] as Array).append(altar_light)


static func _build_chapel_rose_window(host: Node, 
	parent_node: Node3D,
	rname: String,
	center_pos: Vector3,
	radius_m: float,
	yaw_deg: float
) -> void:
	## Builds a circular Gothic stained-glass Rose Window using R33 translucent stained-glass materials
	## (z offset >= 0.035m inside mullion crossbars -> 0 ZF2, 0 opaque sky backdrop).
	if parent_node == null:
		return
	var root := Node3D.new()
	root.name = rname
	root.position = center_pos
	root.rotation_degrees.y = yaw_deg
	parent_node.add_child(root)
	host._mats.mark_no_batch(root)

	var frame_m: Material = host._mats.get_world_mat("timber_beam_dark", Vector2.ONE, Color(0.92, 0.86, 0.78))
	var gold_m: StandardMaterial3D = host._make_std_mat(Color(0.90, 0.72, 0.28), 0.24, 0.88)

	var emit_ring_3d := func(st: SurfaceTool, r0: float, r1: float, hz: float, segs: int) -> void:
		for i in range(segs):
			var a0: float = float(i) * TAU / float(segs)
			var a1: float = float(i + 1) * TAU / float(segs)
			var c0 := cos(a0)
			var s0 := sin(a0)
			var c1 := cos(a1)
			var s1 := sin(a1)
			var i0f := Vector3(c0 * r0, s0 * r0, hz)
			var i1f := Vector3(c1 * r0, s1 * r0, hz)
			var o0f := Vector3(c0 * r1, s0 * r1, hz)
			var o1f := Vector3(c1 * r1, s1 * r1, hz)
			var i0b := Vector3(c0 * r0, s0 * r0, -hz)
			var i1b := Vector3(c1 * r0, s1 * r0, -hz)
			var o0b := Vector3(c0 * r1, s0 * r1, -hz)
			var o1b := Vector3(c1 * r1, s1 * r1, -hz)
			BuildingKit._emit_quad(st, i0f, o0f, o1f, i1f, Vector3(0, 0, 1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
			BuildingKit._emit_quad(st, i1b, o1b, o0b, i0b, Vector3(0, 0, -1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
			var rn := Vector3(cos((a0 + a1) * 0.5), sin((a0 + a1) * 0.5), 0.0)
			BuildingKit._emit_quad(st, o0f, o0b, o1b, o1f, rn, Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0))
			BuildingKit._emit_quad(st, i1f, i1b, i0b, i0f, -rn, Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0))

	var st_frame := SurfaceTool.new()
	st_frame.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r_outer: float = radius_m
	var r_rim_in: float = radius_m - 0.14
	var r_mid_in: float = radius_m * 0.46 - 0.04
	var r_mid_out: float = radius_m * 0.46 + 0.04
	var r_hub: float = 0.24
	emit_ring_3d.call(st_frame, r_rim_in, r_outer, 0.065, 24)
	emit_ring_3d.call(st_frame, r_mid_in, r_mid_out, 0.036, 24)

	# 12 radial non-overlapping tracery spokes (between hub -> mid ring -> outer rim)
	for k in range(12):
		var ang: float = deg_to_rad(15.0 + float(k) * 30.0)
		var dir := Vector3(cos(ang), sin(ang), 0.0)
		var perp := Vector3(-sin(ang), cos(ang), 0.0) * 0.028
		var hz: float = 0.036
		for seg_v in [[r_hub, r_mid_in], [r_mid_out, r_rim_in]]:
			var seg: Array = seg_v as Array
			var ra: float = float(seg[0])
			var rb: float = float(seg[1])
			var p0f := dir * ra - perp + Vector3(0, 0, hz)
			var p1f := dir * rb - perp + Vector3(0, 0, hz)
			var p2f := dir * rb + perp + Vector3(0, 0, hz)
			var p3f := dir * ra + perp + Vector3(0, 0, hz)
			var p0b := p0f - Vector3(0, 0, hz * 2.0)
			var p1b := p1f - Vector3(0, 0, hz * 2.0)
			var p2b := p2f - Vector3(0, 0, hz * 2.0)
			var p3b := p3f - Vector3(0, 0, hz * 2.0)
			BuildingKit._emit_quad(st_frame, p0f, p1f, p2f, p3f, Vector3(0, 0, 1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
			BuildingKit._emit_quad(st_frame, p3b, p2b, p1b, p0b, Vector3(0, 0, -1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
			BuildingKit._emit_quad(st_frame, p0f, p0b, p1b, p1f, -perp.normalized(), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0))
			BuildingKit._emit_quad(st_frame, p2f, p2b, p3b, p3f, perp.normalized(), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0))

	var frame_mesh := st_frame.commit()
	if frame_mesh != null:
		var fmi := MeshInstance3D.new()
		fmi.name = "RoseTraceryWheel"
		fmi.mesh = frame_mesh
		fmi.material_override = frame_m
		root.add_child(fmi)
		host._mats.mark_no_batch(fmi)

	# Central brass mandala boss (0.095m Z clear of spokes 0.036m)
	host._add_local_cyl(root, "RoseCenterHub", Vector3.ZERO, r_hub, 0.14, gold_m, r_hub * 0.85, Vector3(90.0, 0.0, 0.0))

	# 12 jewel-toned translucent stained-glass radial wedge panes (4 cathedral jewel colors)
	var tints: Array[Color] = [
		Color(0.90, 0.24, 0.32, 0.34),  # Ruby Rose
		Color(0.24, 0.56, 0.98, 0.34),  # Sapphire Blue
		Color(0.98, 0.76, 0.24, 0.34),  # Amber Gold
		Color(0.24, 0.80, 0.64, 0.34),  # Windbell Emerald
	]
	for ti in range(4):
		var st_g := SurfaceTool.new()
		st_g.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in range(ti, 12, 4):
			var a0: float = deg_to_rad(15.0 + float(k) * 30.0 + 1.5)
			var a1: float = deg_to_rad(15.0 + float(k + 1) * 30.0 - 1.5)
			var am: float = (a0 + a1) * 0.5
			for band_v in [[r_hub, r_mid_in], [r_mid_out, r_rim_in]]:
				var bd: Array = band_v as Array
				var ra: float = float(bd[0])
				var rb: float = float(bd[1])
				var q0 := Vector3(cos(a0) * ra, sin(a0) * ra, 0.0)
				var q1 := Vector3(cos(a0) * rb, sin(a0) * rb, 0.0)
				var qm := Vector3(cos(am) * rb, sin(am) * rb, 0.0)
				var q2 := Vector3(cos(a1) * rb, sin(a1) * rb, 0.0)
				var q3 := Vector3(cos(a1) * ra, sin(a1) * ra, 0.0)
				var qm_a := Vector3(cos(am) * ra, sin(am) * ra, 0.0)
				BuildingKit._emit_quad(st_g, q0, q1, qm, qm_a, Vector3(0, 0, 1), Vector2(0, 0), Vector2(0, 1), Vector2(0.5, 1), Vector2(0.5, 0))
				BuildingKit._emit_quad(st_g, qm_a, qm, q2, q3, Vector3(0, 0, 1), Vector2(0.5, 0), Vector2(0.5, 1), Vector2(1, 1), Vector2(1, 0))
		var gm := st_g.commit()
		if gm != null:
			var gmi := MeshInstance3D.new()
			gmi.name = "RoseGlass_%d" % ti
			gmi.mesh = gm
			gmi.material_override = host._mats.get_stained_glass_mat(tints[ti])
			gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(gmi)
			host._mats.mark_no_batch(gmi)


static func _build_chapel_pipe_organ(host: Node, bld: Dictionary, floor_idx: int, local_base: Vector3) -> void:
	var fg: Node3D = host._floor_group(bld, floor_idx)
	if fg == null:
		return
	var root: Node3D = Node3D.new()
	root.name = "ChapelBrassPipeOrgan"
	root.position = local_base
	fg.add_child(root)
	host._mats.mark_no_batch(root)

	var oak_m: Material = host._mats.get_world_mat("timber_beam_dark", Vector2.ONE, Color(0.92, 0.84, 0.76))
	var brass_m: StandardMaterial3D = host._make_std_mat(Color(0.90, 0.72, 0.28), 0.22, 0.88)
	var key_m: StandardMaterial3D = host._make_std_mat(Color(0.97, 0.95, 0.88), 0.42)
	var seat_m: Material = host._mats.get_world_mat("rug_crimson_gold", Vector2.ONE, Color(0.68, 0.16, 0.18))

	host._add_local_box(root, "ConsoleBody", Vector3(0.0, 0.52, 0.55), Vector3(2.40, 1.04, 0.90), oak_m)
	host._add_local_box(root, "KeyboardDeck", Vector3(0.0, 0.88, 1.02), Vector3(1.45, 0.12, 0.34), key_m)
	host._add_local_box(root, "MusicDesk", Vector3(0.0, 1.10, 0.86), Vector3(0.95, 0.22, 0.08), brass_m, Vector3(-16.0, 0.0, 0.0))
	host._add_local_box(root, "OrganBench", Vector3(0.0, 0.26, 1.55), Vector3(1.55, 0.52, 0.42), oak_m)
	host._add_local_box(root, "BenchCushion", Vector3(0.0, 0.54, 1.55), Vector3(1.48, 0.06, 0.38), seat_m)

	for side_x in [-2.85, 2.85]:
		var sname: String = "L" if side_x < 0.0 else "R"
		host._add_local_box(root, "WindChest_" + sname, Vector3(side_x, 0.65, 0.0), Vector3(1.80, 1.30, 0.95), oak_m)
		host._add_local_box(root, "TowerBack_" + sname, Vector3(side_x, 2.68, -0.32), Vector3(1.76, 2.75, 0.26), oak_m)
		host._add_local_box(root, "CrownCornice_" + sname, Vector3(side_x, 4.02, -0.05), Vector3(1.94, 0.22, 1.02), oak_m)
		for pi in range(7):
			var px: float = side_x + (-0.66 + float(pi) * 0.22)
			var arch_t: float = 1.0 - absf(float(pi) - 3.0) / 3.2
			var ph: float = 1.65 + arch_t * 0.92
			host._add_local_cyl(root, "Pipe_%s_%d" % [sname, pi], Vector3(px, 1.30 + ph * 0.5, 0.14), 0.068, ph, brass_m)

	var sb: StaticBody3D = host._solid_body(bld)
	if sb != null:
		BuildingKit._add_col_shape(sb, "ChapelOrganConsole_Col", local_base + Vector3(0.0, 0.60, 0.85), Vector3(2.50, 1.20, 1.85), Vector3.ZERO)
		BuildingKit._add_col_shape(sb, "ChapelOrganTowerL_Col", local_base + Vector3(-2.85, 2.08, 0.0), Vector3(1.96, 4.16, 1.04), Vector3.ZERO)
		BuildingKit._add_col_shape(sb, "ChapelOrganTowerR_Col", local_base + Vector3( 2.85, 2.08, 0.0), Vector3(1.96, 4.16, 1.04), Vector3.ZERO)


static func _build_choir_music_stand(host: Node, bld: Dictionary, floor_idx: int, sname: String, local_base: Vector3, yaw_deg: float) -> void:
	var fg: Node3D = host._floor_group(bld, floor_idx)
	if fg == null:
		return
	var root: Node3D = Node3D.new()
	root.name = sname
	root.position = local_base
	root.rotation_degrees.y = yaw_deg
	fg.add_child(root)
	host._mats.mark_no_batch(root)
	var oak_m: Material = host._mats.get_world_mat("wood_oak_furniture", Vector2.ONE, Color.WHITE)
	var page_m: Material = host._mats.get_world_mat("bounty_board_parchment", Vector2.ONE, Color(0.98, 0.95, 0.88))
	host._add_local_box(root, "Base", Vector3(0.0, 0.04, 0.0), Vector3(0.42, 0.08, 0.42), oak_m)
	host._add_local_cyl(root, "Post", Vector3(0.0, 0.54, 0.0), 0.04, 0.92, oak_m)
	host._add_local_box(root, "Desk", Vector3(0.0, 1.05, 0.0), Vector3(0.58, 0.05, 0.40), oak_m, Vector3(28.0, 0.0, 0.0))
	host._add_local_box(root, "Hymnal", Vector3(0.0, 1.09, 0.02), Vector3(0.42, 0.04, 0.30), page_m, Vector3(28.0, 0.0, 0.0))
	BuildingKit.add_cyl_furniture_col(bld, sname + "_CylCol", local_base + Vector3(0.0, 0.58, 0.0), 0.36, 1.16, BuildingKit.LAYER_SOLID)


static func _build_chapel_chime_rack(host: Node, bld: Dictionary, floor_idx: int, local_base: Vector3, yaw_deg: float) -> void:
	var fg: Node3D = host._floor_group(bld, floor_idx)
	if fg == null:
		return
	var root: Node3D = Node3D.new()
	root.name = "ChapelSanctuaryChimeRack"
	root.position = local_base
	root.rotation_degrees.y = yaw_deg
	fg.add_child(root)
	host._mats.mark_no_batch(root)
	var oak_m: Material = host._mats.get_world_mat("timber_beam_dark", Vector2.ONE, Color.WHITE)
	var brass_m: StandardMaterial3D = host._make_std_mat(Color(0.90, 0.72, 0.28), 0.24, 0.88)
	host._add_local_box(root, "FootL", Vector3(-0.78, 0.06, 0.0), Vector3(0.22, 0.12, 0.48), oak_m)
	host._add_local_box(root, "FootR", Vector3( 0.78, 0.06, 0.0), Vector3(0.22, 0.12, 0.48), oak_m)
	host._add_local_box(root, "PostL", Vector3(-0.78, 1.02, 0.0), Vector3(0.14, 1.84, 0.14), oak_m)
	host._add_local_box(root, "PostR", Vector3( 0.78, 1.02, 0.0), Vector3(0.14, 1.84, 0.14), oak_m)
	host._add_local_box(root, "CrossBeam", Vector3(0.0, 1.98, 0.0), Vector3(1.80, 0.16, 0.18), oak_m)
	for ci in range(5):
		var cx: float = -0.52 + float(ci) * 0.26
		var ch: float = 0.65 + float(ci) * 0.12
		host._add_local_cyl(root, "ChimeTube_%d" % ci, Vector3(cx, 1.90 - ch * 0.5, 0.0), 0.045, ch, brass_m)
	var sb: StaticBody3D = host._solid_body(bld)
	if sb != null:
		BuildingKit._add_col_shape(sb, "ChapelChimeRack_Col", local_base + Vector3(0.0, 1.02, 0.0), Vector3(1.82, 2.05, 0.50), Vector3(0.0, yaw_deg, 0.0))


# ===========================================================================
# 3. mayor_manor — 镇长莫里斯官邸与市政厅 (22x8.8x16m, 1F 0.0 / 2F +4.4 / RF +8.8m)
# ===========================================================================
static func build_mayor_manor(host: Node) -> void:
	var bid: String = "mayor_manor"
	var bc: Dictionary = host._get_contract_building(bid)
	var center: Vector3 = host._vec3_from_var(bc.get("center", [-45.0, 18.0, 12.0]), Vector3(-45.0, 18.0, 12.0))
	var face_xz: Vector2 = host._vec2_from_var(bc.get("face_target_xz", [-26.0, 32.0]), Vector2(-26.0, 32.0))
	var sz: Vector3 = host._vec3_from_var(bc.get("size", [22.0, 8.8, 16.0]), Vector3(22.0, 8.8, 16.0))

	var wall_tex: String = str(bc.get("wall_tex", "curb_stone"))
	var lower_wall_tex: String = str(bc.get("lower_wall_tex", "curb_stone"))
	var facade_style: String = str(bc.get("facade_style", "mayor"))
	var ext_stair_side: String = str(bc.get("ext_stair_side", "west"))
	var plinth_tex: String = str(bc.get("plinth_tex", "stone_foundation"))
	var roof_tex: String = str(bc.get("roof_tex", "roof_terracotta"))
	var floor_tex: String = str(bc.get("floor_tex", "wood_planks_oak"))
	var floor_2f_tex: String = str(bc.get("floor_2f_tex", "wood_planks_oak"))

	var windows: Array[Dictionary] = [
		{"wall": "north", "offset": -5.6, "y": 2.35, "w": 1.8, "h": 1.8},
		{"wall": "north", "offset":  0.0, "y": 2.35, "w": 1.8, "h": 1.8},
		{"wall": "north", "offset":  5.6, "y": 2.35, "w": 1.8, "h": 1.8},
		{"wall": "north", "offset": -6.0, "y": 6.55, "w": 1.8, "h": 1.8},
		{"wall": "north", "offset":  6.0, "y": 6.55, "w": 1.8, "h": 1.8},
		{"wall": "south", "offset": -5.8, "y": 2.35, "w": 1.8, "h": 1.8},
		{"wall": "south", "offset":  5.8, "y": 2.35, "w": 1.8, "h": 1.8},
		{"wall": "south", "offset": -5.8, "y": 6.55, "w": 1.8, "h": 1.8},
		{"wall": "south", "offset":  0.0, "y": 6.55, "w": 1.8, "h": 1.8},
		{"wall": "south", "offset":  5.8, "y": 6.55, "w": 1.8, "h": 1.8},
		{"wall": "west",  "offset": -3.8, "y": 2.35, "w": 1.6, "h": 1.8},
		{"wall": "west",  "offset":  3.8, "y": 2.35, "w": 1.6, "h": 1.8},
		{"wall": "west",  "offset": -3.8, "y": 6.55, "w": 1.6, "h": 1.8},
		{"wall": "west",  "offset":  3.8, "y": 6.55, "w": 1.6, "h": 1.8},
		{"wall": "east",  "offset": -5.6, "y": 2.35, "w": 1.5, "h": 1.7},
		{"wall": "east",  "offset":  5.6, "y": 2.35, "w": 1.5, "h": 1.7},
		{"wall": "east",  "offset": -5.6, "y": 6.55, "w": 1.5, "h": 1.7},
		{"wall": "east",  "offset":  5.6, "y": 6.55, "w": 1.5, "h": 1.7},
	]

	var stair_open_rect: Rect2 = Rect2(6.83, -3.69, 2.68, 7.78)
	var atrium_rect: Rect2 = Rect2(-3.2, -3.2, 6.8, 4.7)

	var bld: Dictionary = BuildingKit.build_in_place_building(host._world_parent, host._mats, {
		"id": bid,
		"name_zh": str(bc.get("name_zh", "镇长莫里斯官邸与市政厅")),
		"center": center,
		"face_target_xz": face_xz,
		"size": sz,
		"plinth_y": float(bc.get("plinth_y", 0.20)),
		"has_basement_cutout": false,
		"has_rooftop_garden": true,
		"rooftop_label_zh": str(bc.get("rooftop_label_zh", "顶楼玫瑰空中花园")),
		"rooftop_openings": [{"side": "west", "s0": -8.20, "s1": -6.35}],
		"parapet_h": 0.96,
		"floors": [
			{"idx": 0, "code": "1F", "label_zh": "1F 市政议事大厅", "y_local": 0.0, "ceil_h": 4.4},
			{"idx": 1, "code": "2F", "label_zh": "2F 镇长书房与城志馆", "y_local": 4.4, "ceil_h": 4.4},
		],
		"wall_tex": wall_tex,
		"lower_wall_tex": lower_wall_tex,
		"facade_style": facade_style,
		"ext_stair_side": ext_stair_side,
		"plinth_tex": plinth_tex,
		"roof_tex": roof_tex,
		"floor_tex": floor_tex,
		"floor_2f_tex": floor_2f_tex,
		"roof_rafter_tex": "timber_beam_dark",
		"door_style": str(bc.get("door_style", "tavern")),
		"door_width": float(bc.get("door_width", 2.8)),
		"door_height": float(bc.get("door_height", 3.0)),
		"door_x": 0.0,
		"door_2f": {"side": "west", "offset": 0.80, "y": 4.4, "width": 2.2, "height": 2.65, "style": "tavern"},
		"sign_kind": "mayor",
		"has_chimney": false,  # Keeps West-North rooftop stair landing completely unobstructed
		"has_dormers": false,
		"windows": windows,
		"stair_openings": [{"floor_idx": 1, "rect_xz": stair_open_rect}],
		"atrium_rect_xz": atrium_rect,
	})

	# West Exterior Stone-Timber Staircases + 2F Balcony (z in [-0.90, +2.50], straddling bridge landing cleanly!) -> Rooftop Rose Garden
	BuildingKit.add_2f_balcony_and_door(bld, host._mats, "west", 4.4, 0.80, 3.4, 2.15, "tavern", [
		{"edge": "right", "s0": -1.05, "s1": 1.05},
		{"edge": "left",  "s0": -1.05, "s1": 1.05},
	])
	BuildingKit.add_exterior_staircase(
		bld, host._mats, "ManorExtStair_1F_2F",
		Vector3(-12.16, -0.20, 8.60), Vector3(-12.16, 4.37, 2.53),
		1.80, 14, "stone_foundation", "timber_beam_dark", 0
	)
	BuildingKit.seal_wall_stair_crevice(bld, host._mats, "ManorWestCreviceSeal_Lo", Vector3(-11.0475, 0.275, 3.81), Vector3(0.045, 1.35, 2.38), "curb_stone", 0)
	BuildingKit.seal_wall_stair_crevice(bld, host._mats, "ManorWestCreviceSeal_Hi", Vector3(-11.0475, 0.425, 6.245), Vector3(0.045, 1.65, 2.41), "curb_stone", 0)
	host._record_audit(bld, 0, "manor_ext_stair_1f_2f", "官邸西翼外石梯", Vector3(-12.16, -0.20, 5.55), Vector3(1.80, 4.6, 6.1), "stair", -0.20)
	BuildingKit.add_exterior_staircase(
		bld, host._mats, "ManorExtStair_2F_RF",
		Vector3(-12.16, 4.40, -0.93), Vector3(-12.16, 8.77, -6.49),
		1.80, 14, "wood_oak_furniture", "timber_beam_dark", 1
	)
	host._record_audit(bld, 1, "manor_ext_stair_2f_rf", "官邸玫瑰天台外梯", Vector3(-12.16, 4.40, -0.75), Vector3(1.80, 4.4, 5.6), "stair")
	host._add_rooftop_stair_landing(bld, "ManorRooftopLanding", "west", -8.12, -6.53, 2.15)
	BuildingKit.apply_building_facade_craft(bld, host._mats, facade_style)

	# Carpeted Grand Interior Staircase (East wing): 1F -> 2F (+4.4m)
	BuildingKit.add_interior_staircase(
		bld, host._mats, "ManorGrandStair_1F_2F", 0, 1,
		Vector3(8.2, 0.0, -3.6), Vector3(8.2, 4.4, 4.0),
		2.3, 18, "rug_crimson_gold", "wood_oak_furniture"
	)
	host._record_audit(bld, 0, "manor_stair_1f_2f", "官邸红毯大理阶梯", Vector3(8.2, 0.0, 0.2), Vector3(2.3, 4.4, 7.6), "stair")

	host._add_atrium_guardrails(bld, 1, "ManorAtriumRail", atrium_rect, "wood_oak_furniture")
	host._add_stair_well_guardrails(bld, 1, "ManorStairRail", stair_open_rect, "south", "wood_oak_furniture")

	# -----------------------------------------------------------------------
	# 1F (y = 0.0m): Centered Crimson Civic Hall, Council Table + Defense Map
	# -----------------------------------------------------------------------
	BuildingKit.add_floor_rug(bld, host._mats, 0, "ManorEntryRunner", Vector3(0.0, 0.0, 2.25), Vector2(3.0, 8.10), 0.0, Color(0.74, 0.16, 0.16))
	BuildingKit.add_floor_rug(bld, host._mats, 0, "ManorCouncilCarpet", Vector3(0.0, 0.0, -4.2), Vector2(6.6, 4.4), 0.0, Color(0.70, 0.18, 0.18))

	BuildingKit.add_floor_prop_box(bld, host._mats, 0, "ManorCouncilTop", Vector3(0.0, 0.80, -4.2), Vector3(4.4, 0.12, 1.40), "wood_oak_furniture", 1.4, Color(0.92, 0.82, 0.72), 0.0, true, BuildingKit.LAYER_SOLID)
	BuildingKit.add_floor_prop_box(bld, host._mats, 0, "ManorCouncilPedL", Vector3(-1.4, 0.37, -4.2), Vector3(0.46, 0.74, 0.82), "timber_beam_dark", 1.2, Color.WHITE, 0.0, true, BuildingKit.LAYER_SOLID)
	BuildingKit.add_floor_prop_box(bld, host._mats, 0, "ManorCouncilPedR", Vector3( 1.4, 0.37, -4.2), Vector3(0.46, 0.74, 0.82), "timber_beam_dark", 1.2, Color.WHITE, 0.0, true, BuildingKit.LAYER_SOLID)
	host._record_audit(bld, 0, "manor_council_table", "市政大型橡木议事桌", Vector3(0.0, 0.0, -4.2), Vector3(4.4, 0.92, 1.4))

	var fg0: Node3D = host._floor_group(bld, 0)
	if fg0 != null:
		var map_m: Material = host._mats.get_world_mat("bounty_board_parchment", Vector2.ONE, Color(0.97, 0.92, 0.82))
		host._add_local_box(fg0, "WindbellDefenseMap", Vector3(0.0, 0.875, -4.2), Vector3(1.65, 0.03, 0.96), map_m, Vector3(0.0, 5.0, 0.0))
		host._add_reading_lamp(fg0, "CouncilLamp_L", Vector3(-1.55, 0.86, -4.35))
		host._add_open_tome_stack(fg0, "CouncilCharter", Vector3(1.25, 0.86, -4.18), -12.0, Color(0.58, 0.16, 0.16))

	for cx in [-1.2, 0.0, 1.2]:
		host._add_velvet_chair(bld, 0, "CouncilChair_N_%d" % int((cx + 2.0) * 10.0), Vector3(cx, 0.0, -5.15), 0.0)
		host._add_velvet_chair(bld, 0, "CouncilChair_S_%d" % int((cx + 2.0) * 10.0), Vector3(cx, 0.0, -3.25), 180.0)
	host._add_velvet_chair(bld, 0, "CouncilChair_W", Vector3(-2.55, 0.0, -4.2),  90.0, Color(0.68, 0.16, 0.18), 1.08)
	host._add_velvet_chair(bld, 0, "CouncilChair_E", Vector3( 2.55, 0.0, -4.2), -90.0, Color(0.68, 0.16, 0.18), 1.08)

	BuildingKit.add_counter(bld, host._mats, 0, "ManorSecretaryDesk", Vector3(-6.8, 0.0, -5.6), 2.4, 0.85, 0.98, 20.0, "wood_oak_furniture")
	host._record_audit(bld, 0, "manor_secretary_desk", "书记官市政城志案桌", Vector3(-6.8, 0.0, -5.6), Vector3(2.4, 0.98, 0.85))
	if fg0 != null:
		host._add_open_tome_stack(fg0, "MayorChronicleFolio", Vector3(-6.75, 0.98, -5.56), 20.0, Color(0.58, 0.16, 0.16))
		host._add_reading_lamp(fg0, "SecretaryLamp", Vector3(-7.45, 0.98, -5.78))

	BuildingKit.add_bookshelf(bld, host._mats, 0, "ManorCivicShelf_W", Vector3(-10.24, 0.0, 0.0), 2.8, 2.85, 90.0)
	BuildingKit.add_bookshelf(bld, host._mats, 0, "ManorCivicShelf_WS", Vector3(-10.24, 0.0, 6.05), 1.7, 2.85, 90.0)
	host._record_audit(bld, 0, "manor_civic_shelf", "市政厅西壁档案柜", Vector3(-10.24, 0.0, 0.0), Vector3(0.6, 2.85, 2.8))

	BuildingKit.add_pennant_banner(bld, host._mats, "north", "ManorBanner1F_N_L", Vector3(-2.8, 1.98, -7.56), 0.84, 1.40, 0.0, "crimson_gold")
	BuildingKit.add_pennant_banner(bld, host._mats, "north", "ManorBanner1F_N_R", Vector3( 2.8, 1.98, -7.56), 0.84, 1.40, 0.0, "crimson_gold")
	BuildingKit.add_pennant_banner(bld, host._mats, "north", "ManorBanner1F_N_FarW", Vector3(-8.4, 1.98, -7.56), 0.84, 1.40, 0.0, "crimson_gold")
	BuildingKit.add_weapon_shield_trophy(bld, host._mats, "west", "ManorCivicCrest_W", Vector3(-10.56, 2.15, -6.2), 1.05, 1.18, 90.0)
	BuildingKit.add_floor_wall_sconce(bld, host._mats, 0, "north", "ManorSconce1F_N", Vector3(4.0, 2.65, -7.58), 0.0, 1.85, 13.0)
	BuildingKit.add_floor_wall_sconce(bld, host._mats, 0, "south", "ManorSconce1F_SL", Vector3(-2.9, 2.65, 7.58), 180.0, 1.80, 13.0)
	BuildingKit.add_floor_wall_sconce(bld, host._mats, 0, "south", "ManorSconce1F_SR", Vector3( 2.9, 2.65, 7.58), 180.0, 1.80, 13.0)
	BuildingKit.add_ceiling_chandelier(bld, host._mats, "ManorChandelier_Main", Vector3(0.0, 8.58, -1.0), 2.1, 1.10, 2.5, 18.0)
	BuildingKit.add_ceiling_chandelier(bld, host._mats, "ManorChandelier_West", Vector3(-6.2, 8.58, 2.6), 1.4, 0.82, 2.0, 14.0)

	# -----------------------------------------------------------------------
	# 2F (y = +4.4m): Mayor Study, Stone Hearth Fireplace, Brass Globe, Archives (clear at West 2F door!)
	# -----------------------------------------------------------------------
	BuildingKit.add_floor_rug(bld, host._mats, 1, "MayorStudyCarpet", Vector3(0.0, 4.4, -5.2), Vector2(8.6, 3.6), 0.0, Color(0.68, 0.16, 0.18))
	BuildingKit.add_floor_rug(bld, host._mats, 1, "MayorWestCarpet", Vector3(-6.6, 4.4, 0.4), Vector2(4.4, 6.8), 0.0, Color(0.52, 0.68, 0.90))

	BuildingKit.add_hearth_fireplace(bld, host._mats, 1, "MayorStudyHearth", Vector3(0.0, 4.4, -7.12), 0.0, 1.0, 8.48)
	host._record_audit(bld, 1, "mayor_study_hearth", "镇长书房石砌壁炉", Vector3(0.0, 4.4, -7.12), Vector3(2.2, 4.08, 1.15), "hero_prop")
	BuildingKit.add_weapon_shield_trophy(bld, host._mats, "east", "MayorCivicCrest_E", Vector3(10.56, 6.55, 0.0), 1.15, 1.20, -90.0)

	BuildingKit.add_floor_prop_box(bld, host._mats, 1, "MayorDeskTop", Vector3(-0.2, 5.18, -4.75), Vector3(2.50, 0.12, 1.10), "timber_beam_dark", 1.3, Color(0.95, 0.85, 0.78), 0.0, true, BuildingKit.LAYER_SOLID)
	BuildingKit.add_floor_prop_box(bld, host._mats, 1, "MayorDeskPedL", Vector3(-1.15, 4.78, -4.75), Vector3(0.46, 0.76, 0.92), "wood_oak_furniture", 1.2, Color(0.75, 0.62, 0.52), 0.0, true, BuildingKit.LAYER_SOLID)
	BuildingKit.add_floor_prop_box(bld, host._mats, 1, "MayorDeskPedR", Vector3( 0.75, 4.78, -4.75), Vector3(0.46, 0.76, 0.92), "wood_oak_furniture", 1.2, Color(0.75, 0.62, 0.52), 0.0, true, BuildingKit.LAYER_SOLID)
	host._record_audit(bld, 1, "mayor_writing_desk", "镇长红木书桌", Vector3(-0.2, 4.4, -4.75), Vector3(2.5, 0.92, 1.1))
	var fg1: Node3D = host._floor_group(bld, 1)
	if fg1 != null:
		host._add_reading_lamp(fg1, "MayorDeskLamp", Vector3(0.78, 5.24, -4.85))
		host._add_open_tome_stack(fg1, "MayorLedger", Vector3(-0.28, 5.24, -4.70), 6.0, Color(0.60, 0.16, 0.16))

	host._add_velvet_chair(bld, 1, "MayorDeskChair", Vector3(-0.2, 4.4, -5.65), 0.0, Color(0.68, 0.16, 0.18), 1.12)
	host._add_velvet_chair(bld, 1, "MayorLoungeChair_W", Vector3(-2.6, 4.4, -4.85),  35.0, Color(0.24, 0.42, 0.58), 1.05)
	host._add_velvet_chair(bld, 1, "MayorLoungeChair_E", Vector3( 2.3, 4.4, -4.85), -35.0, Color(0.24, 0.42, 0.58), 1.05)

	_build_brass_globe_stand(host, bld, 1, Vector3(-5.8, 4.4, 0.2))
	host._record_audit(bld, 1, "mayor_brass_globe", "黄金星象地球仪", Vector3(-5.8, 4.4, 0.2), Vector3(0.95, 1.52, 0.95))

	var manor_shelves: Array[Dictionary] = [
		{"n": "ArchiveShelf_NW",  "p": Vector3(-9.0, 4.4, -7.24), "w": 2.1, "yaw": 0.0},
		{"n": "ArchiveShelf_NCW", "p": Vector3(-3.3, 4.4, -7.24), "w": 2.0, "yaw": 0.0},
		{"n": "ArchiveShelf_NCE", "p": Vector3( 3.3, 4.4, -7.24), "w": 2.0, "yaw": 0.0},
		{"n": "ArchiveShelf_NE",  "p": Vector3( 9.0, 4.4, -7.24), "w": 2.1, "yaw": 0.0},
		{"n": "ArchiveShelf_WN",  "p": Vector3(-10.24, 4.4, -6.05), "w": 1.7, "yaw": 90.0},
		{"n": "ArchiveShelf_WS",  "p": Vector3(-10.24, 4.4,  6.05), "w": 1.7, "yaw": 90.0},
	]
	for ms_v in manor_shelves:
		var ms: Dictionary = ms_v as Dictionary
		var m_pos: Vector3 = ms["p"] as Vector3
		var m_w: float = float(ms["w"])
		BuildingKit.add_bookshelf(bld, host._mats, 1, str(ms["n"]), m_pos, m_w, 3.35, float(ms["yaw"]))
		host._record_audit(bld, 1, str(ms["n"]).to_lower(), "城志档案通顶书柜", m_pos, Vector3(m_w, 3.35, 0.6))

	# Waist-high oak charter credenzas along South 2F edge (clear of overhead camera sightlines)
	host._add_low_oak_credenza(bld, 1, "ManorCredenza_SW", Vector3(-7.8, 4.4, 7.20), 2.1, 180.0, Color(0.58, 0.16, 0.16))
	host._add_low_oak_credenza(bld, 1, "ManorCredenza_SE", Vector3( 7.8, 4.4, 7.20), 2.1, 180.0, Color(0.24, 0.42, 0.56))

	BuildingKit.add_floor_wall_sconce(bld, host._mats, 1, "north", "ManorSconce2F_NL", Vector3(-1.8, 6.75, -7.58), 0.0, 1.9, 13.0)
	BuildingKit.add_floor_wall_sconce(bld, host._mats, 1, "north", "ManorSconce2F_NR", Vector3( 1.8, 6.75, -7.58), 0.0, 1.9, 13.0)
	BuildingKit.add_pennant_banner(bld, host._mats, "west", "ManorBanner2F_W1", Vector3(-10.56, 6.45, -1.65), 0.72, 1.35, 90.0, "teal_gold")
	BuildingKit.add_pennant_banner(bld, host._mats, "west", "ManorBanner2F_W2", Vector3(-10.56, 6.45,  2.48), 0.72, 1.35, 90.0, "teal_gold")

	# -----------------------------------------------------------------------
	# Rooftop (y_local = +8.8m): Walkable Rooftop Rose Garden
	# -----------------------------------------------------------------------
	_build_manor_rooftop_rose_garden(host, bld)

	# -----------------------------------------------------------------------
	# NPCs & Interactive Anchors (Morris stays outdoors at Fountain Plaza with [1,0,2,1]!)
	# -----------------------------------------------------------------------
	host._add_npc(bld, 0, "manor_clerk", "官邸书记官 菲奥娜", "villager_f", Vector3(-5.4, 0.0, -4.6), 28.0, "mayor_chronicle", [
		"欢迎来到镇长莫里斯的官邸兼市政大厅，这一桌摆的正是港湾防务与水渠巡检总图。",
		"莫里斯镇长一早在中央风铃喷泉广场迎接归来的冒险者，二楼还留着他的私人书房与百年城志档案馆，随时可以登阶一观。"
	])
	host._add_npc(bld, 0, "manor_guard", "官邸近卫队长 雷恩", "guard_rain", Vector3(-3.3, 0.0, 4.4), 15.0, "", [
		"冠顶与上城三座主建筑都已连通空中天桥与天台露台，沿西侧外梯还能直达玫瑰空中花园。",
		"东侧那道铺着红毯的宽橡木楼梯通往二楼书房，还请脚步轻些，莫惊扰了档案官核对城志。"
	])
	host._add_npc(bld, 1, "manor_archivist", "城志档案官 霍华德", "patron_b", Vector3(-4.8, 4.4, -4.4), 22.0, "", [
		"这些顶到檐梁的书柜按年份收着晨风镇建镇以来的每一册地契、海难赈济录与水车修缮账本。",
		"推开西侧阳台木门不仅能吹到瀑布山岚，沿着橡木外梯再上一层便是莫里斯镇长亲手照料的玫瑰空中花园。"
	])
	host._add_npc(bld, 2, "manor_florist", "官邸花匠 艾薇", "villager_f", Vector3(-3.0, 8.83, 5.2), 30.0, "", [
		"欢迎来到镇长官邸顶楼的玫瑰空中花园！从花亭向西俯瞰，能一眼望见翡翠瀑布跃过峡谷拱桥注入半月海湾。",
		"顺着西侧崖壁阶梯栈桥往下走，还能直通晨风大酒馆二楼露台呢。"
	])

	host._add_interact(bld, 0, "mayor_chronicle_desk", "晨风市政历史典籍", "guild_lore", "mayor_chronicle", Vector3(-5.8, 0.0, -4.9), 2.7, [
		"案头上摊开的《晨风市政大事纪》详细记载了四层台地城墙与港湾防波堤的扩建始末。"
	])
	host._add_interact(bld, 1, "mayor_study_hearth", "镇长书房壁炉与手稿桌", "guild_lore", "", Vector3(-0.2, 4.4, -3.7), 2.4, [
		"壁炉薪火正暖，镇长红木书桌上压着未写完的港湾关税改制草案与封印蜡。"
	])
	host._add_interact(bld, 2, "manor_rooftop_rose_gazebo", "官邸玫瑰观瀑花亭", "guild_lore", "", Vector3(5.4, 8.83, 1.4), 2.5, [
		"攀满红粉玫瑰的木构花亭正对着西麓飞瀑与碧蓝海湾，阵阵清凉水雾随晨风拂面而来。"
	])

	MidBuilder.add_rooftop_grass_tufts(bld, host._mats, 8.83, 330404, 56, [Rect2(-5.90, -4.40, 1.80, 1.80)], host._npc_anchors, host._interact_anchors)
	host._register_building(bld)


static func _build_manor_rooftop_rose_garden(host: Node, bld: Dictionary) -> void:
	var rg: Node3D = bld.get("rooftop_grp", null) as Node3D
	if rg == null:
		return
	var ry: float = float(bld.get("rooftop_y_local", 8.8))
	var turf_y: float = ry + 0.03  # Flush atop GardenTurf (+0.03m); keeps [0,1]->[2.2,-1.5] & Chest_04 [-5.0,-3.5] clear!

	# 1. Tiered Stone Rose-Fountain Planter at (-4.8, turf_y, 3.4) with CylinderShape3D collider
	var f_pos: Vector3 = Vector3(-4.8, turf_y, 3.4)
	var froot: Node3D = Node3D.new()
	froot.name = "ManorRooftopFountainPlanter"
	froot.position = f_pos
	rg.add_child(froot)
	host._mats.mark_no_batch(froot)

	var stone_m: Material = host._mats.get_world_mat("curb_stone", Vector2.ONE, Color(0.96, 0.94, 0.90))
	var water_m: Material = host._mats.get_world_mat("water_stone_moss", Vector2.ONE, Color(0.46, 0.82, 0.88), false, false, 0.20)
	var foliage_m: Material = host._mats.get_world_mat("grass_terrace_wheat", Vector2.ONE, Color(0.44, 0.78, 0.38))
	var rose_m: StandardMaterial3D = host._make_std_mat(Color(0.92, 0.24, 0.34), 0.55)
	var rose_pink_m: StandardMaterial3D = host._make_std_mat(Color(0.98, 0.62, 0.70), 0.55)
	var brass_m: StandardMaterial3D = host._make_std_mat(Color(0.90, 0.72, 0.28), 0.24, 0.88)

	host._add_local_cyl(froot, "OuterRim", Vector3(0.0, 0.24, 0.0), 1.20, 0.48, stone_m, 1.16)
	host._add_local_cyl(froot, "PoolWater", Vector3(0.0, 0.47, 0.0), 0.96, 0.10, water_m, 0.96)
	host._add_local_cyl(froot, "CenterShaft", Vector3(0.0, 0.68, 0.0), 0.28, 0.80, stone_m, 0.22)
	host._add_local_cyl(froot, "UpperBowl", Vector3(0.0, 1.12, 0.0), 0.44, 0.14, stone_m, 0.58)
	host._add_local_cyl(froot, "BrassSpout", Vector3(0.0, 1.32, 0.0), 0.09, 0.28, brass_m, 0.03)
	for ri in range(6):
		var ang: float = float(ri) * TAU / 6.0
		var rx: float = cos(ang) * 0.86
		var rz: float = sin(ang) * 0.86
		host._add_local_cyl(froot, "Bush_%d" % ri, Vector3(rx, 0.57, rz), 0.24, 0.24, foliage_m, 0.20)
		host._add_local_cyl(froot, "Bloom_%d" % ri, Vector3(rx, 0.72, rz), 0.16, 0.12, rose_m if (ri % 2 == 0) else rose_pink_m, 0.12)

	BuildingKit.add_cyl_furniture_col(bld, "ManorRooftopFountain_CylCol", f_pos + Vector3(0.0, 0.72, 0.0), 1.24, 1.44, BuildingKit.LAYER_SOLID)
	host._record_audit(bld, 2, "manor_rooftop_fountain", "官邸顶楼玫瑰喷泉花池", f_pos, Vector3(2.48, 1.44, 2.48), "hero_prop", turf_y)

	# 2. Garden Gazebo Pavilion at (6.0, turf_y, 2.2) (3.6 x 3.6m, 4 posts w/ CylinderShape3D, canopy, bench & lantern)
	var gaz_pos: Vector3 = Vector3(6.0, turf_y, 2.2)
	var gaz: Node3D = Node3D.new()
	gaz.name = "ManorRooftopGazebo"
	gaz.position = gaz_pos
	rg.add_child(gaz)
	host._mats.mark_no_batch(gaz)

	var oak_m: Material = host._mats.get_world_mat("wood_oak_furniture", Vector2.ONE, Color(0.92, 0.82, 0.70))
	var dark_m: Material = host._mats.get_world_mat("timber_beam_dark", Vector2.ONE, Color.WHITE)
	var cushion_m: Material = host._mats.get_world_mat("rug_crimson_gold", Vector2.ONE, Color(0.76, 0.22, 0.24))

	# Warm Flagstone Garden Walkway connecting Fountain -> Rose Trellises -> Open Rose Pergola -> Tea Table
	_build_manor_garden_walkway(host, bld, ry)

	for sx in [-1.55, 1.55]:
		for sz in [-1.55, 1.55]:
			host._add_local_cyl(gaz, "PostPlinth_%d_%d" % [int(sx), int(sz)], Vector3(sx, 0.14, sz), 0.22, 0.28, stone_m, 0.18)
			host._add_local_cyl(gaz, "PostShaft_%d_%d" % [int(sx), int(sz)], Vector3(sx, 1.46, sz), 0.11, 2.36, dark_m, 0.10)
			BuildingKit.add_cyl_furniture_col(bld, "ManorGazeboPostCol_%d_%d" % [int(sx), int(sz)], gaz_pos + Vector3(sx, 1.32, sz), 0.24, 2.64, BuildingKit.LAYER_SOLID)

	# Crisp HD-2D Pixel-Timber Open Rose Pergola Roof (replaces low-poly umbrella cone; >= 0.04m Y clear -> 0 ZF2)
	host._add_local_box(gaz, "GazeboRoofRingN", Vector3(0.0, 2.74, -1.55), Vector3(3.48, 0.18, 0.20), oak_m)
	host._add_local_box(gaz, "GazeboRoofRingS", Vector3(0.0, 2.74,  1.55), Vector3(3.48, 0.18, 0.20), oak_m)
	host._add_local_box(gaz, "GazeboRoofRingW", Vector3(-1.55, 2.74, 0.0), Vector3(0.20, 0.18, 2.86), oak_m)
	host._add_local_box(gaz, "GazeboRoofRingE", Vector3( 1.55, 2.74, 0.0), Vector3(0.20, 0.18, 2.86), oak_m)
	for ri_idx in range(5):
		var rz: float = -1.20 + float(ri_idx) * 0.60
		host._add_local_box(gaz, "PergolaRafter_%d" % ri_idx, Vector3(0.0, 2.94, rz), Vector3(3.84, 0.14, 0.14), dark_m)
	for pi_idx in range(5):
		var px: float = -1.20 + float(pi_idx) * 0.60
		host._add_local_box(gaz, "PergolaPurlin_%d" % pi_idx, Vector3(px, 3.10, 0.0), Vector3(0.10, 0.10, 3.74), oak_m)
	for vx in [-1.15, 0.0, 1.15]:
		host._add_local_box(gaz, "PergolaVine_%.1f" % vx, Vector3(vx, 3.16, 0.0), Vector3(0.38, 0.16, 3.40), foliage_m)
		for bz in [-1.25, -0.42, 0.42, 1.25]:
			host._add_local_cyl(gaz, "PergolaRose_%.1f_%.1f" % [vx, bz], Vector3(vx, 3.33, bz), 0.13, 0.10, rose_m if int(absf(vx + bz) * 3.0) % 2 == 0 else rose_pink_m, 0.11)
	for cx in [-1.55, 1.55]:
		for cz in [-1.55, 1.55]:
			host._add_local_box(gaz, "PergolaKneeX_%d_%d" % [int(cx), int(cz)], Vector3(cx - signf(cx) * 0.24, 2.48, cz), Vector3(0.46, 0.10, 0.10), dark_m, Vector3(0.0, 0.0, signf(cx) * 40.0))

	# Cozy cushioned gazebo bench on East side inside gazebo
	host._add_local_box(gaz, "BenchBase", Vector3(0.95, 0.22, 0.0), Vector3(0.56, 0.44, 1.85), oak_m)
	host._add_local_box(gaz, "BenchCushion", Vector3(0.95, 0.48, 0.0), Vector3(0.50, 0.08, 1.76), cushion_m)
	BuildingKit._add_col_shape(host._solid_body(bld), "ManorGazeboBench_Col", gaz_pos + Vector3(0.95, 0.30, 0.0), Vector3(0.58, 0.60, 1.88))

	var g_lantern: Node3D = Prop3DLib.add_3d_lantern(gaz, host._mats, "GazeboHangingLantern", Vector3(0.0, 2.48, 0.0), 0.34, 0.42, 1.85, false)
	if g_lantern != null:
		host._mats.mark_no_batch(g_lantern)
	var g_omni: OmniLight3D = OmniLight3D.new()
	g_omni.name = "ManorGazeboOmni"
	g_omni.position = gaz_pos + Vector3(0.0, 2.45, 0.0)
	g_omni.light_color = Color("#FFD698")
	g_omni.light_energy = 1.85
	g_omni.omni_range = 14.0
	g_omni.shadow_enabled = false
	g_omni.visible = false
	rg.add_child(g_omni)
	(bld["all_lights"] as Array).append(g_omni)
	host._record_audit(bld, 2, "manor_rooftop_gazebo", "官邸玫瑰空中花亭", gaz_pos, Vector3(3.6, 3.8, 3.6), "hero_prop", turf_y)

	# 3. 3 Blooming Rose Trellis Arches (posts collided via CylinderShape3D!)
	var trellises: Array = [
		["ManorRoseTrellis_N", Vector3( 0.0, turf_y, -5.0), 0.0],
		["ManorRoseTrellis_S", Vector3(-0.4, turf_y,  5.2), 0.0],
		["ManorRoseTrellis_E", Vector3( 6.0, turf_y, -4.4), 90.0],
	]
	for tr_v in trellises:
		var ta: Array = tr_v as Array
		_add_rose_trellis_arch(host, bld, str(ta[0]), ta[1] as Vector3, float(ta[2]), oak_m, foliage_m, rose_m, rose_pink_m)

	# 4. Rose Planter Beds & Afternoon Tea Table overlooking Waterfall & Harbor
	BuildingKit.add_rooftop_planter(bld, host._mats, "ManorRosePlanter_W",  Vector3(-7.6, turf_y,  0.4), Vector2(0.8, 2.2), 0.0, Color(0.95, 0.34, 0.46))
	BuildingKit.add_rooftop_planter(bld, host._mats, "ManorRosePlanter_SW", Vector3(-7.6, turf_y,  5.6), Vector2(2.2, 0.8), 0.0, Color(0.98, 0.62, 0.72))
	BuildingKit.add_rooftop_planter(bld, host._mats, "ManorRosePlanter_SE", Vector3( 2.4, turf_y,  5.6), Vector2(2.2, 0.8), 0.0, Color(0.95, 0.34, 0.46))
	BuildingKit.add_rooftop_planter(bld, host._mats, "ManorRosePlanter_NE", Vector3( 8.2, turf_y, -5.8), Vector2(2.0, 0.8), 0.0, Color(0.98, 0.62, 0.72))

	BuildingKit.add_rooftop_tea_table(bld, host._mats, "ManorRooftopTeaTable", Vector3(2.8, turf_y, -4.8), 18.0, Color(0.88, 0.34, 0.44))
	host._record_audit(bld, 2, "manor_rooftop_tea_table", "玫瑰花园下午茶圆桌", Vector3(2.8, turf_y, -4.8), Vector3(2.2, 0.9, 1.3), "rooftop_prop", turf_y)


static func _build_manor_garden_walkway(host: Node, bld: Dictionary, ry: float) -> void:
	## Warm flagstone garden stepping walkway connecting Fountain -> Rose Trellises -> Open Rose Pergola (0 ZF2).
	var rg: Node3D = bld.get("rooftop_grp", null) as Node3D
	if rg == null:
		return
	var wroot := Node3D.new()
	wroot.name = "ManorGardenWalkway"
	rg.add_child(wroot)
	host._mats.mark_no_batch(wroot)

	var stone_m: Material = host._mats.get_world_mat("plaza_flagstone", Vector2(1.4, 1.4), Color(0.98, 0.94, 0.88))
	var curb_m: Material = host._mats.get_world_mat("curb_stone", Vector2(1.4, 1.4), Color(0.94, 0.88, 0.82))
	var cy: float = ry + 0.020  # [ry-0.028, ry+0.068], >= 0.028m clear of GardenTurf [ry, ry+0.035]
	var pavers: Array = [
		# West-East walk from Fountain (-4.8, 3.4) to Open Rose Pergola (6.0, 2.2)
		[Vector2(-2.9, 2.2), Vector2(1.12, 1.18)],
		[Vector2(-1.6, 2.2), Vector2(1.08, 1.18)],
		[Vector2(-0.2, 2.2), Vector2(1.24, 1.24)],
		[Vector2( 1.2, 2.2), Vector2(1.12, 1.18)],
		[Vector2( 2.5, 2.2), Vector2(1.08, 1.18)],
		[Vector2( 3.8, 2.2), Vector2(1.12, 1.18)],
		[Vector2( 5.1, 2.2), Vector2(1.18, 1.34)],
		# South-North rose-trellis path through (-0.4, 5.2) and (0.0, -5.0)
		[Vector2(-0.4, 6.2), Vector2(1.14, 0.96)],
		[Vector2(-0.4, 5.0), Vector2(1.14, 1.04)],
		[Vector2(-0.3, 3.7), Vector2(1.14, 1.10)],
		[Vector2(-0.1, 0.7), Vector2(1.14, 1.18)],
		[Vector2( 0.0,-0.8), Vector2(1.14, 1.18)],
		[Vector2( 0.0,-2.3), Vector2(1.14, 1.18)],
		[Vector2( 0.0,-3.7), Vector2(1.14, 1.08)],
		[Vector2( 0.0,-5.0), Vector2(1.14, 1.04)],
		# Fountain SE step-out for florist Ivy + Tea-table spur
		[Vector2(-3.0, 5.1), Vector2(1.20, 1.10)],
		[Vector2( 1.3,-3.4), Vector2(1.04, 1.04)],
		[Vector2( 2.6,-3.2), Vector2(1.04, 1.04)],
	]
	for pi in range(pavers.size()):
		var pa: Array = pavers[pi] as Array
		var pt: Vector2 = pa[0] as Vector2
		var sz: Vector2 = pa[1] as Vector2
		host._add_local_box(wroot, "GardenPaver_%d" % pi, Vector3(pt.x, cy, pt.y), Vector3(sz.x, 0.096, sz.y), stone_m if (pi % 2 == 0) else curb_m)


static func _add_rose_trellis_arch(host: Node, 
	bld: Dictionary,
	tname: String,
	local_base: Vector3,
	yaw_deg: float,
	oak_m: Material,
	foliage_m: Material,
	rose_a: StandardMaterial3D,
	rose_b: StandardMaterial3D
) -> void:
	var rg: Node3D = bld.get("rooftop_grp", null) as Node3D
	if rg == null:
		return
	var root: Node3D = Node3D.new()
	root.name = tname
	root.position = local_base
	root.rotation_degrees.y = yaw_deg
	rg.add_child(root)
	host._mats.mark_no_batch(root)

	var by: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	for sx in [-1.15, 1.15]:
		host._add_local_box(root, "TrellisPost_%d" % int(sx), Vector3(sx, 1.24, 0.0), Vector3(0.14, 2.48, 0.14), oak_m)
		host._add_local_box(root, "TrellisVine_%d" % int(sx), Vector3(sx, 1.22, 0.0), Vector3(0.24, 1.92, 0.24), foliage_m)
		host._add_local_cyl(root, "TrellisRoseA_%d" % int(sx), Vector3(sx, 1.05, 0.12), 0.11, 0.12, rose_a)
		host._add_local_cyl(root, "TrellisRoseB_%d" % int(sx), Vector3(sx, 1.72, -0.12), 0.11, 0.12, rose_b)
		BuildingKit.add_cyl_furniture_col(bld, "%s_PostCol_%d" % [tname, int(sx)], local_base + by * Vector3(sx, 1.24, 0.0), 0.20, 2.48, BuildingKit.LAYER_SOLID)

	host._add_local_box(root, "TrellisTopBeam", Vector3(0.0, 2.54, 0.0), Vector3(2.74, 0.14, 0.46), oak_m)
	host._add_local_box(root, "TrellisTopVine", Vector3(0.0, 2.66, 0.0), Vector3(2.42, 0.14, 0.42), foliage_m)
	for rx in [-0.72, 0.0, 0.72]:
		host._add_local_cyl(root, "TrellisTopRose_%.1f" % rx, Vector3(rx, 2.75, 0.0), 0.14, 0.12, rose_a if absf(rx) > 0.1 else rose_b)


static func _build_brass_globe_stand(host: Node, bld: Dictionary, floor_idx: int, local_base: Vector3) -> void:
	var fg: Node3D = host._floor_group(bld, floor_idx)
	if fg == null:
		return
	var root: Node3D = Node3D.new()
	root.name = "MayorBrassGlobe"
	root.position = local_base
	fg.add_child(root)
	host._mats.mark_no_batch(root)

	var oak_m: Material = host._mats.get_world_mat("wood_oak_furniture", Vector2.ONE, Color(0.84, 0.72, 0.60))
	var brass_m: StandardMaterial3D = host._make_std_mat(Color(0.88, 0.70, 0.28), 0.26, 0.88)
	var globe_m: Material = host._mats.get_world_mat("plaster_sage_trim", Vector2(2.0, 2.0), Color(0.62, 0.78, 0.74))

	host._add_local_cyl(root, "PedestalBase", Vector3(0.0, 0.08, 0.0), 0.42, 0.16, oak_m, 0.34)
	host._add_local_cyl(root, "PedestalCol", Vector3(0.0, 0.46, 0.0), 0.10, 0.62, oak_m)
	host._add_local_cyl(root, "EquatorRing", Vector3(0.0, 1.06, 0.0), 0.48, 0.06, brass_m)
	host._add_local_box(root, "MeridianArc", Vector3(0.0, 1.06, 0.0), Vector3(0.86, 0.86, 0.06), brass_m, Vector3(0.0, 22.0, 23.0))

	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.36
	sm.height = 0.72
	var gmi: MeshInstance3D = MeshInstance3D.new()
	gmi.name = "GlobeSphere"
	gmi.mesh = sm
	gmi.position = Vector3(0.0, 1.06, 0.0)
	gmi.material_override = globe_m
	root.add_child(gmi)
	host._mats.mark_no_batch(gmi)

	BuildingKit.add_cyl_furniture_col(bld, "MayorBrassGlobe_CylCol", local_base + Vector3(0.0, 0.76, 0.0), 0.48, 1.52, BuildingKit.LAYER_SOLID)
