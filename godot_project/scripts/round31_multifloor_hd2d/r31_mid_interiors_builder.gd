extends Node
class_name R31MidInteriorsBuilder

## Round 31 Mid-Ring (+9.0m) Permanent Exterior Shells + Isolated Multi-Floor Interiors Builder.
## Builds exterior permanent shells (R31BuildingKit.build_exterior_shell) AND full 2–3 floor
## isolated enclosed interiors (R31BuildingKit.build_isolated_interior_shell) for all 4 Mid-Ring buildings
## (9 playable floors total):
##   1. grand_tavern    — 晨风旅馆与大酒馆 (B1 Wine Cellar / 1F Hearth Bar / 2F Mezzanine & 3 Suites)
##   2. hawk_smithy     — 霍克武器与防具工坊 (1F Blazing Forge / 2F Knight Armory Gallery & Blueprints)
##   3. alchemy_atelier — 星露道具与炼金杂货馆 (1F Item & Potion Shop / 2F Distillation Lab & Herb Greenhouse)
##   4. mia_bakery      — 米娅蜂蜜面包坊与茶室 (1F Brick Oven & Mia / 2F Sunlit Afternoon Tea Salon)

const R27Props3D := preload("res://scripts/round27_nextgen/r27_prop_3d_library.gd")
const R31Kit := preload("res://scripts/round31_multifloor_hd2d/r31_building_kit.gd")

const LAYER_WALKABLE: int = 1
const LAYER_SOLID: int = 2
const LAYER_GUARDRAIL: int = 32

# Verbatim locked original 4 lines & expressions [1, 0, 2, 3] for Mia
const LOCKED_MIA_LINES: Array[String] = [
	"早安，艾伦！刚出炉的蜂蜜面包香气飘满整条街呢，你准备出北门巡逻吗？",
	"我往你的行囊里放好了 4 份治疗草药和 3 瓶魔力以太，战斗中按【道具】就能立刻使用哦。",
	"还有个小诀窍：战斗中全队共享一条【极限槽】，攻击和受伤都会攒满它，100% 时能发动金色合击必杀！",
	"巴隆会用重盾守住前排，莉娜的星辉愈疗能同时治疗全队，快去北门外和他们汇合吧！",
]

var _ext_parent: Node3D = null
var _int_parent: Node3D = null
var _mats: R30Materials = null
var _contract: Dictionary = {}

var _ext_shells: Array[Dictionary] = []
var _int_halls: Array[Dictionary] = []
var _npc_anchors: Array[Dictionary] = []
var _shop_anchors: Array[Dictionary] = []
var _interact_anchors: Array[Dictionary] = []
var _audit_items: Array[Dictionary] = []

var _anim_t: float = 0.0
var _flame_plumes: Array[Dictionary] = []
var _floating_crystals: Array[Dictionary] = []
var _bellows_boards: Array[Dictionary] = []
var _pulse_lights: Array[Dictionary] = []
var _rail_posts: Array[Dictionary] = []


func setup(
	p_ext_parent: Node3D,
	p_int_parent: Node3D,
	p_mats: R30Materials,
	p_contract: Dictionary
) -> void:
	_ext_parent = p_ext_parent
	_int_parent = p_int_parent
	_mats = p_mats
	_contract = p_contract


func build_all() -> void:
	_clear_state()
	if _ext_parent == null or _int_parent == null or _mats == null:
		return

	var cmap: Dictionary = _index_contract_buildings(_contract)
	_build_grand_tavern(cmap)
	_build_hawk_smithy(cmap)
	_build_alchemy_atelier(cmap)
	_build_mia_bakery(cmap)


func _clear_state() -> void:
	for ext_b: Dictionary in _ext_shells:
		var er: Node3D = ext_b.get("root", null) as Node3D
		if er != null and is_instance_valid(er):
			er.queue_free()
	for hall: Dictionary in _int_halls:
		var pr: Node3D = hall.get("pocket_root", null) as Node3D
		if pr != null and is_instance_valid(pr):
			pr.queue_free()
	_ext_shells.clear()
	_int_halls.clear()
	_npc_anchors.clear()
	_shop_anchors.clear()
	_interact_anchors.clear()
	_audit_items.clear()
	_anim_t = 0.0
	_flame_plumes.clear()
	_floating_crystals.clear()
	_bellows_boards.clear()
	_pulse_lights.clear()
	_rail_posts.clear()


func step_animations(dt: float) -> void:
	var step_dt: float = clampf(dt, 0.0, 0.1)
	_anim_t += step_dt

	for fp: Dictionary in _flame_plumes:
		var fn: Node3D = fp.get("node", null) as Node3D
		if fn != null and is_instance_valid(fn) and fn.is_visible_in_tree():
			var ph: float = float(fp.get("phase", 0.0))
			fn.scale = Vector3(
				1.0 + 0.05 * sin(_anim_t * 8.6 + ph),
				0.94 + 0.12 * sin(_anim_t * 12.2 + 0.5 + ph),
				1.0 + 0.05 * cos(_anim_t * 9.8 + ph)
			)

	for fc: Dictionary in _floating_crystals:
		var cn: Node3D = fc.get("node", null) as Node3D
		if cn != null and is_instance_valid(cn) and cn.is_visible_in_tree():
			var base_y: float = float(fc.get("base_y", 0.0))
			var ph: float = float(fc.get("phase", 0.0))
			cn.position.y = base_y + sin(_anim_t * 2.2 + ph) * 0.045
			cn.rotation_degrees.y = wrapf(cn.rotation_degrees.y + step_dt * 34.0, 0.0, 360.0)

	for bb: Dictionary in _bellows_boards:
		var bn: Node3D = bb.get("node", null) as Node3D
		if bn != null and is_instance_valid(bn) and bn.is_visible_in_tree():
			var base_y: float = float(bb.get("base_y", 0.0))
			var ph: float = float(bb.get("phase", 0.0))
			var pump: float = 0.5 + 0.5 * sin(_anim_t * 2.8 + ph)
			bn.position.y = base_y + pump * 0.09
			bn.rotation_degrees.z = -4.0 + pump * 10.0

	for pl: Dictionary in _pulse_lights:
		var ol: OmniLight3D = pl.get("light", null) as OmniLight3D
		if ol != null and is_instance_valid(ol) and ol.visible and ol.is_visible_in_tree():
			var base_e: float = float(pl.get("base", 1.8))
			var ph: float = float(pl.get("phase", 0.0))
			var spd: float = float(pl.get("speed", 6.0))
			var amp: float = float(pl.get("amp", 0.08))
			ol.light_energy = base_e * (1.0 + amp * sin(_anim_t * spd + ph))


func get_exterior_shells() -> Array[Dictionary]:
	return _ext_shells.duplicate()


func get_interior_halls() -> Array[Dictionary]:
	return _int_halls.duplicate()


func get_npc_anchors() -> Array[Dictionary]:
	return _npc_anchors.duplicate(true)


func get_shop_anchors() -> Array[Dictionary]:
	return _shop_anchors.duplicate(true)


func get_interact_anchors() -> Array[Dictionary]:
	return _interact_anchors.duplicate(true)


func get_audit_items() -> Array[Dictionary]:
	return _audit_items.duplicate(true)


# ---------------------------------------------------------------------------
# Contract & Anchor Helpers
# ---------------------------------------------------------------------------
func _index_contract_buildings(contract: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var raw: Variant = contract.get("buildings", [])
	if raw is Array:
		for item: Variant in (raw as Array):
			if item is Dictionary:
				var d: Dictionary = item as Dictionary
				var bid: String = str(d.get("id", ""))
				if not bid.is_empty():
					out[bid] = d
	return out


func _merge_contract_cfg(cmap: Dictionary, bid: String, defaults: Dictionary) -> Dictionary:
	var cfg: Dictionary = defaults.duplicate(true)
	if cmap.has(bid):
		var c: Dictionary = cmap[bid] as Dictionary
		for key_s: String in ["name_zh", "center", "face_target_xz", "ext_size", "pocket_origin", "int_size", "floors", "door_style", "door_width", "door_height", "service"]:
			if c.has(key_s):
				cfg[key_s] = c[key_s]
	return cfg


func _register_ext_and_hall(ext_cfg: Dictionary, int_cfg: Dictionary) -> Dictionary:
	var ext_b: Dictionary = R31Kit.build_exterior_shell(_ext_parent, _mats, ext_cfg)
	_ext_shells.append(ext_b)
	for ai: Variant in (ext_b.get("audit_items", []) as Array):
		if ai is Dictionary:
			_audit_items.append((ai as Dictionary).duplicate())

	var hall: Dictionary = R31Kit.build_isolated_interior_shell(_int_parent, _mats, int_cfg)
	_int_halls.append(hall)
	return hall


func _hall_floor_y(hall: Dictionary, floor_idx: int) -> float:
	var floors: Array = hall.get("floors", []) as Array
	for fv: Variant in floors:
		if fv is Dictionary and int((fv as Dictionary).get("idx", 0)) == floor_idx:
			return float((fv as Dictionary).get("y_local", 0.0))
	return 0.0


func _hall_wpos(hall: Dictionary, floor_idx: int, local_pos: Vector3) -> Vector3:
	var po: Vector3 = hall.get("pocket_origin", Vector3.ZERO) as Vector3
	return po + Vector3(local_pos.x, _hall_floor_y(hall, floor_idx) + local_pos.y, local_pos.z)


func _hall_record_audit(
	hall: Dictionary,
	floor_idx: int,
	id_str: String,
	cat: String,
	local_xz_y: Vector3,
	size: Vector3
) -> void:
	var fy_local: float = _hall_floor_y(hall, floor_idx)
	var po: Vector3 = hall.get("pocket_origin", Vector3.ZERO) as Vector3
	var wpos: Vector3 = po + Vector3(local_xz_y.x, fy_local, local_xz_y.z)
	_audit_items.append({
		"id": id_str,
		"category": cat,
		"pos": wpos,
		"size": size,
		"floor_y": po.y + fy_local,
		"yaw": 0.0,
		"node": hall.get("pocket_root", null),
	})


func _add_hall_col_box(
	hall: Dictionary,
	cname: String,
	local_center: Vector3,
	size: Vector3,
	yaw_deg: float = 0.0,
	col_layer: int = LAYER_SOLID
) -> void:
	var body: StaticBody3D = R31Kit._get_interior_col_body(hall, col_layer)
	R31Kit._add_col_shape(body, cname, local_center, size, Vector3(0.0, yaw_deg, 0.0))


func _add_hall_col_cyl(
	hall: Dictionary,
	cname: String,
	local_center: Vector3,
	radius: float,
	height: float,
	col_layer: int = LAYER_SOLID
) -> void:
	var body: StaticBody3D = R31Kit._get_interior_col_body(hall, col_layer)
	R31Kit._add_cyl_col_shape(body, cname, local_center, radius, height)


func _add_hall_light(
	hall: Dictionary,
	floor_idx: int,
	lname: String,
	local_pos: Vector3,
	col: Color,
	energy: float,
	range_m: float,
	amp: float = 0.06,
	speed: float = 5.5
) -> OmniLight3D:
	var fg: Node3D = R31Kit._get_floor_parent(hall, floor_idx)
	var fy: float = _hall_floor_y(hall, floor_idx)
	var ol: OmniLight3D = OmniLight3D.new()
	ol.name = lname
	ol.position = Vector3(local_pos.x, fy + local_pos.y, local_pos.z)
	ol.light_color = col
	ol.light_energy = energy
	ol.omni_range = range_m
	ol.omni_attenuation = 1.22
	ol.shadow_enabled = false
	ol.visible = false
	fg.add_child(ol)
	(hall["all_lights"] as Array).append(ol)
	_pulse_lights.append({
		"light": ol,
		"base": energy,
		"phase": local_pos.x * 0.7 + local_pos.z * 0.9,
		"amp": amp,
		"speed": speed,
	})
	return ol


func _add_hall_npc(
	hall: Dictionary,
	floor_idx: int,
	nid: String,
	char_key: String,
	name_zh: String,
	local_pos: Vector3,
	yaw_deg: float,
	role: String,
	service: String = "",
	shop_id: String = "",
	dialogue_id: String = "",
	lines: Array[String] = []
) -> void:
	var d: Dictionary = {
		"id": nid,
		"char_key": char_key,
		"name": name_zh,
		"name_zh": name_zh,
		"kind": "resident",
		"role": role,
		"service": service,
		"shop_id": shop_id,
		"dialogue_id": dialogue_id,
		"pos": _hall_wpos(hall, floor_idx, local_pos),
		"yaw_deg": yaw_deg,
		"tier": "+9m",
		"space": str(hall["id"]),
		"floor_idx": floor_idx,
	}
	if not lines.is_empty():
		d["lines"] = lines.duplicate()
	_npc_anchors.append(d)


func _add_hall_shop(
	hall: Dictionary,
	floor_idx: int,
	sid: String,
	name_zh: String,
	title_zh: String,
	service: String,
	shop_type: String,
	npc_id: String,
	local_pos: Vector3,
	yaw_deg: float,
	label_zh: String
) -> void:
	_shop_anchors.append({
		"id": sid,
		"name": name_zh,
		"title": title_zh,
		"service": service,
		"shop_type": shop_type,
		"pos": _hall_wpos(hall, floor_idx, local_pos),
		"yaw_deg": yaw_deg,
		"npc_id": npc_id,
		"radius": 3.0,
		"label": label_zh,
		"prompt": label_zh,
		"space": str(hall["id"]),
		"floor_idx": floor_idx,
	})


func _add_hall_interact(
	hall: Dictionary,
	floor_idx: int,
	iid: String,
	kind: String,
	name_zh: String,
	label_zh: String,
	local_pos: Vector3,
	line_txt: String = "",
	cost_gold: int = 0
) -> void:
	var d: Dictionary = {
		"id": iid,
		"kind": kind,
		"name": name_zh,
		"label": label_zh,
		"pos": _hall_wpos(hall, floor_idx, local_pos),
		"radius": 3.0,
		"space": str(hall["id"]),
		"floor_idx": floor_idx,
	}
	if not line_txt.is_empty():
		d["line"] = line_txt
	if cost_gold > 0:
		d["cost_gold"] = cost_gold
	_interact_anchors.append(d)


# ---------------------------------------------------------------------------
# Reusable Architectural & Furniture Helpers (Strictly Floor/Wall Scoped)
# ---------------------------------------------------------------------------
func _has_rail_post(hall_id: String, floor_idx: int, pt: Vector3) -> bool:
	for rp: Dictionary in _rail_posts:
		if str(rp["hall"]) == hall_id and int(rp["floor"]) == floor_idx:
			var prev: Vector3 = rp["pt"] as Vector3
			if Vector2(prev.x - pt.x, prev.z - pt.z).length() < 0.16:
				return true
	return false


func _add_balustrade_run(
	hall: Dictionary,
	floor_idx: int,
	rname: String,
	p0_local: Vector3,
	p1_local: Vector3,
	height_m: float = 1.00
) -> void:
	var fy: float = _hall_floor_y(hall, floor_idx)
	var hall_id: String = str(hall["id"])
	var p0: Vector3 = Vector3(p0_local.x, fy, p0_local.z)
	var p1: Vector3 = Vector3(p1_local.x, fy, p1_local.z)
	var delta: Vector3 = p1 - p0
	var run_len: float = Vector2(delta.x, delta.z).length()
	if run_len < 0.25:
		return
	var dir_v: Vector3 = delta / run_len
	var yaw_deg: float = rad_to_deg(atan2(delta.x, delta.z))
	var skip_p0: bool = _has_rail_post(hall_id, floor_idx, p0)
	var skip_p1: bool = _has_rail_post(hall_id, floor_idx, p1)

	var n_posts: int = maxi(2, int(round(run_len / 1.50)) + 1)
	var post_h: float = height_m - 0.12
	for i: int in range(n_posts):
		if i == 0 and skip_p0:
			continue
		if i == n_posts - 1 and skip_p1:
			continue
		var t: float = float(i) / float(n_posts - 1)
		var pt: Vector3 = p0.lerp(p1, t)
		R31Kit.add_floor_prop_box(
			hall, _mats, floor_idx, "%s_Post_%d" % [rname, i],
			pt + Vector3(0.0, post_h * 0.5, 0.0), Vector3(0.10, post_h, 0.10),
			"timber_beam_dark", 1.2, Color.WHITE, yaw_deg, false
		)
		_rail_posts.append({"hall": hall_id, "floor": floor_idx, "pt": pt})

	var top_p0: Vector3 = p0 + dir_v * (0.09 if skip_p0 else -0.05)
	var top_p1: Vector3 = p1 - dir_v * (0.09 if skip_p1 else -0.05)
	var top_len: float = maxf(0.16, Vector2(top_p1.x - top_p0.x, top_p1.z - top_p0.z).length())
	var top_mid: Vector3 = (top_p0 + top_p1) * 0.5
	R31Kit.add_floor_prop_box(
		hall, _mats, floor_idx, rname + "_TopRail",
		top_mid + Vector3(0.0, height_m - 0.05, 0.0), Vector3(0.12, 0.10, top_len),
		"wood_oak_furniture", 2.0, Color.WHITE, yaw_deg, false
	)

	var mid_p0: Vector3 = p0 + dir_v * (0.09 if skip_p0 else 0.07)
	var mid_p1: Vector3 = p1 - dir_v * (0.09 if skip_p1 else 0.07)
	var mid_len: float = maxf(0.16, Vector2(mid_p1.x - mid_p0.x, mid_p1.z - mid_p0.z).length())
	var mid_mid: Vector3 = (mid_p0 + mid_p1) * 0.5
	R31Kit.add_floor_prop_box(
		hall, _mats, floor_idx, rname + "_MidRail",
		mid_mid + Vector3(0.0, height_m * 0.48, 0.0), Vector3(0.06, 0.07, mid_len),
		"timber_beam_dark", 1.8, Color.WHITE, yaw_deg, false
	)
	var col_mid: Vector3 = (p0 + p1) * 0.5
	_add_hall_col_box(hall, rname + "_Col", col_mid + Vector3(0.0, height_m * 0.54, 0.0), Vector3(0.18, height_m + 0.08, run_len), yaw_deg, LAYER_GUARDRAIL)


func _add_chair(
	hall: Dictionary,
	floor_idx: int,
	cname: String,
	local_base: Vector3,
	yaw_deg: float,
	cushion_tint: Color = Color(0.84, 0.34, 0.28)
) -> void:
	var fy: float = _hall_floor_y(hall, floor_idx)
	var base: Vector3 = Vector3(local_base.x, fy, local_base.z)
	var by: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	R31Kit.add_floor_prop_box(hall, _mats, floor_idx, cname + "_Seat", base + by * Vector3(0.0, 0.24, 0.0), Vector3(0.50, 0.48, 0.50), "wood_oak_furniture", 1.5, Color.WHITE, yaw_deg, true, LAYER_SOLID)
	R31Kit.add_floor_prop_box(hall, _mats, floor_idx, cname + "_Cushion", base + by * Vector3(0.0, 0.52, 0.03), Vector3(0.44, 0.07, 0.38), "rug_crimson_gold", 1.2, cushion_tint, yaw_deg, true, LAYER_SOLID)
	R31Kit.add_floor_prop_box(hall, _mats, floor_idx, cname + "_Back", base + by * Vector3(0.0, 0.78, -0.22), Vector3(0.50, 0.54, 0.10), "timber_beam_dark", 1.5, Color.WHITE, yaw_deg, true, LAYER_SOLID)


func _add_potted_plant(
	hall: Dictionary,
	floor_idx: int,
	pname: String,
	local_pos: Vector3,
	scale_m: float = 0.86,
	yaw_deg: float = 0.0
) -> void:
	var fg: Node3D = R31Kit._get_floor_parent(hall, floor_idx)
	var fy: float = _hall_floor_y(hall, floor_idx)
	var wpos: Vector3 = Vector3(local_pos.x, fy, local_pos.z)
	R27Props3D.add_3d_potted_plant(fg, _mats, pname, wpos, scale_m, yaw_deg)
	_add_hall_col_cyl(hall, pname + "_Col", wpos + Vector3(0.0, 0.46 * scale_m, 0.0), 0.36 * scale_m, 0.92 * scale_m, LAYER_SOLID)


func _add_bottle_cabinet(
	hall: Dictionary,
	floor_idx: int,
	cname: String,
	local_base: Vector3,
	length_z: float,
	height_m: float,
	yaw_deg: float,
	tints_mode: String = "tavern"
) -> void:
	var fg_parent: Node3D = R31Kit._get_floor_parent(hall, floor_idx)
	var fy: float = _hall_floor_y(hall, floor_idx)
	var base: Vector3 = Vector3(local_base.x, fy, local_base.z)
	var by: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))

	var g: Node3D = Node3D.new()
	g.name = cname
	g.position = base
	g.rotation_degrees.y = yaw_deg
	fg_parent.add_child(g)
	_mats.mark_no_batch(g)

	# Disjoint body (+0.04..+0.44), back panel (0.00..+0.04), cornice (>= +0.04 above body), bottles (<= -0.08)
	R31Kit._add_vis_box(g, _mats, "CabBody", Vector3(0.24, height_m * 0.5, 0.0), Vector3(0.40, height_m, length_z), "wood_oak_furniture", 2.8, Color.WHITE, 0.0, false)
	R31Kit._add_vis_box(g, _mats, "CabBack", Vector3(0.02, height_m * 0.5, 0.0), Vector3(0.04, height_m - 0.14, length_z - 0.14), "wood_planks_oak", 2.5, Color(0.58, 0.46, 0.36), 0.0, false)
	R31Kit._add_vis_box(g, _mats, "CabCornice", Vector3(-0.02, height_m + 0.12, 0.0), Vector3(0.94, 0.20, length_z + 0.16), "timber_beam_dark", 2.5, Color.WHITE, 0.0, false)

	var display: Node3D = R27Props3D.add_3d_bar_bottles_cabinet(g, _mats, Vector3(-0.10, 0.0, 0.0), maxf(1.2, length_z - 0.30), -1.0)
	if tints_mode == "alchemy" and display != null:
		var idx: int = 0
		for ch: Node in display.get_children():
			if ch is MeshInstance3D and String(ch.name).begins_with("Bot_"):
				if idx % 3 == 0:
					(ch as MeshInstance3D).material_override = _mats.get_world_mat(
						"plaster_sage_trim", Vector2.ONE, Color(0.40, 1.05, 0.72), false, false, 0.75, Color(0.35, 1.0, 0.72)
					)
				elif idx % 5 == 0:
					(ch as MeshInstance3D).material_override = _mats.get_world_mat(
						"plaster_warm_ochre", Vector2.ONE, Color(1.12, 0.92, 0.36), false, false, 0.65, Color(1.0, 0.82, 0.36)
					)
				idx += 1

	_add_hall_col_box(hall, cname + "_Col", base + by * Vector3(-0.02, (height_m + 0.20) * 0.5, 0.0), Vector3(0.98, height_m + 0.22, length_z + 0.18), yaw_deg, LAYER_SOLID)
	_hall_record_audit(hall, floor_idx, cname.to_lower(), "furniture", local_base, Vector3(0.98, height_m + 0.22, length_z + 0.18))


func _add_wine_cask(
	hall: Dictionary,
	floor_idx: int,
	cname: String,
	local_base: Vector3,
	yaw_deg: float = 0.0
) -> void:
	var fy: float = _hall_floor_y(hall, floor_idx)
	var base: Vector3 = Vector3(local_base.x, fy, local_base.z)
	var by: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var fg_parent: Node3D = R31Kit._get_floor_parent(hall, floor_idx)

	var g: Node3D = Node3D.new()
	g.name = cname
	g.position = base
	g.rotation_degrees.y = yaw_deg
	fg_parent.add_child(g)
	_mats.mark_no_batch(g)

	# Heavy timber cradles + horizontal vintage oak cask + iron bands + brass spigot
	for sz: float in [-0.46, 0.46]:
		R31Kit._add_vis_box(g, _mats, "Cradle_%d" % int(sz * 100.0), Vector3(0.0, 0.18, sz), Vector3(0.96, 0.36, 0.16), "timber_beam_dark", 1.5, Color.WHITE, 0.0, false)
	R31Kit._add_vis_box(g, _mats, "CaskBody", Vector3(0.0, 0.88, 0.0), Vector3(0.98, 0.98, 1.44), "wood_oak_furniture", 1.6, Color(0.90, 0.78, 0.64), 0.0, false)
	for hz: float in [-0.44, 0.0, 0.44]:
		R31Kit._add_vis_box(g, _mats, "Hoop_%d" % int(hz * 100.0), Vector3(0.0, 0.88, hz), Vector3(1.06, 1.06, 0.08), "curb_stone", 1.0, Color(0.30, 0.32, 0.36), 0.0, false)
	R31Kit._add_vis_box(g, _mats, "Spigot", Vector3(0.0, 0.66, 0.78), Vector3(0.10, 0.10, 0.14), "wood_oak_furniture", 0.5, Color(1.25, 1.00, 0.45), 0.0, false)

	_add_hall_col_box(hall, cname + "_Col", base + by * Vector3(0.0, 0.72, 0.0), Vector3(1.10, 1.44, 1.52), yaw_deg, LAYER_SOLID)
	_hall_record_audit(hall, floor_idx, cname.to_lower(), "furniture", local_base, Vector3(1.10, 1.44, 1.52))


func _add_canopy_bed(
	hall: Dictionary,
	floor_idx: int,
	bname: String,
	local_base: Vector3,
	yaw_deg: float,
	quilt_tint: Color
) -> void:
	var fy: float = _hall_floor_y(hall, floor_idx)
	var base: Vector3 = Vector3(local_base.x, fy, local_base.z)
	R31Kit.add_bed(hall, _mats, floor_idx, bname, base, yaw_deg, quilt_tint)
	var by: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	for sx: float in [-0.66, 0.66]:
		for sz: float in [-0.94, 0.94]:
			var p_pos: Vector3 = base + by * Vector3(sx, 1.14, sz)
			R31Kit.add_floor_prop_box(hall, _mats, floor_idx, "%s_Post_%d_%d" % [bname, int(sx * 10.0), int(sz * 10.0)], p_pos, Vector3(0.09, 2.28, 0.09), "timber_beam_dark", 1.2, Color.WHITE, yaw_deg, true, LAYER_SOLID)
	R31Kit.add_floor_prop_box(hall, _mats, floor_idx, bname + "_CanopyTop", base + by * Vector3(0.0, 2.32, 0.0), Vector3(1.48, 0.08, 2.04), "awning_red_cream", 1.8, quilt_tint, yaw_deg, false)


func _add_armor_pedestal(
	hall: Dictionary,
	floor_idx: int,
	aname: String,
	local_base: Vector3,
	yaw_deg: float,
	steel_tint: Color
) -> void:
	var fy: float = _hall_floor_y(hall, floor_idx)
	var base: Vector3 = Vector3(local_base.x, fy, local_base.z)
	var by: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var fg_parent: Node3D = R31Kit._get_floor_parent(hall, floor_idx)

	var g: Node3D = Node3D.new()
	g.name = aname
	g.position = base
	g.rotation_degrees.y = yaw_deg
	fg_parent.add_child(g)
	_mats.mark_no_batch(g)

	R31Kit._add_vis_box(g, _mats, "Pedestal", Vector3(0.0, 0.28, 0.0), Vector3(0.86, 0.56, 0.86), "wood_oak_furniture", 1.8, Color.WHITE, 0.0, false)
	R31Kit._add_vis_box(g, _mats, "StandPole", Vector3(0.0, 1.06, 0.0), Vector3(0.14, 0.96, 0.14), "timber_beam_dark", 1.2, Color.WHITE, 0.0, false)
	R31Kit._add_vis_box(g, _mats, "Cuirass", Vector3(0.0, 1.18, 0.0), Vector3(0.64, 0.68, 0.36), "curb_stone", 1.2, steel_tint, 0.0, false)
	R31Kit._add_vis_box(g, _mats, "Pauldrons", Vector3(0.0, 1.47, 0.0), Vector3(0.82, 0.18, 0.40), "curb_stone", 1.0, steel_tint * 1.06, 0.0, false)
	R31Kit._add_vis_box(g, _mats, "Helm", Vector3(0.0, 1.77, 0.0), Vector3(0.32, 0.34, 0.32), "curb_stone", 1.0, steel_tint * 1.08, 0.0, false)
	R31Kit._add_vis_box(g, _mats, "Plume", Vector3(0.0, 2.01, -0.02), Vector3(0.10, 0.14, 0.24), "awning_red_cream", 0.6, Color(0.95, 0.26, 0.24), 0.0, false)

	_add_hall_col_box(hall, aname + "_Col", base + by * Vector3(0.0, 1.04, 0.0), Vector3(0.88, 2.08, 0.88), yaw_deg, LAYER_SOLID)
	_hall_record_audit(hall, floor_idx, aname.to_lower(), "furniture", local_base, Vector3(0.88, 2.00, 0.88))


func _add_weapon_display_rack(
	hall: Dictionary,
	floor_idx: int,
	rname: String,
	local_base: Vector3,
	length_m: float,
	yaw_deg: float
) -> void:
	var fy: float = _hall_floor_y(hall, floor_idx)
	var base: Vector3 = Vector3(local_base.x, fy, local_base.z)
	var by: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var fg_parent: Node3D = R31Kit._get_floor_parent(hall, floor_idx)

	var g: Node3D = Node3D.new()
	g.name = rname
	g.position = base
	g.rotation_degrees.y = yaw_deg
	fg_parent.add_child(g)
	_mats.mark_no_batch(g)

	R31Kit._add_vis_box(g, _mats, "Base", Vector3(0.0, 0.14, 0.0), Vector3(0.60, 0.28, length_m), "timber_beam_dark", 2.0, Color.WHITE, 0.0, false)
	R31Kit._add_vis_box(g, _mats, "Top", Vector3(0.0, 2.24, 0.0), Vector3(0.60, 0.16, length_m + 0.06), "timber_beam_dark", 2.0, Color.WHITE, 0.0, false)
	for sgn: float in [-1.0, 1.0]:
		R31Kit._add_vis_box(g, _mats, "Post_%d" % int(sgn), Vector3(0.12, 1.22, sgn * (length_m * 0.5 - 0.15)), Vector3(0.16, 1.88, 0.16), "timber_beam_dark", 1.5, Color.WHITE, 0.0, false)
	R31Kit._add_vis_box(g, _mats, "CrossRail", Vector3(0.12, 1.66, 0.0), Vector3(0.12, 0.14, length_m - 0.40), "wood_oak_furniture", 2.0, Color.WHITE, 0.0, false)

	var n_wpns: int = maxi(3, int(round(length_m / 0.62)))
	for wi: int in range(n_wpns):
		var wz: float = lerpf(-length_m * 0.38, length_m * 0.38, float(wi) / float(maxi(1, n_wpns - 1)))
		R31Kit._add_vis_box(g, _mats, "Blade_%d" % wi, Vector3(-0.08, 1.08, wz), Vector3(0.06, 1.22, 0.11), "curb_stone", 0.8, Color(0.92, 0.96, 1.04), 0.0, false)
		R31Kit._add_vis_box(g, _mats, "Guard_%d" % wi, Vector3(-0.08, 1.52, wz), Vector3(0.10, 0.06, 0.32), "wood_oak_furniture", 0.6, Color(1.22, 1.00, 0.48), 0.0, false)

	_add_hall_col_box(hall, rname + "_Col", base + by * Vector3(0.0, 1.16, 0.0), Vector3(0.66, 2.34, length_m + 0.10), yaw_deg, LAYER_SOLID)
	_hall_record_audit(hall, floor_idx, rname.to_lower(), "furniture", local_base, Vector3(0.66, 2.34, length_m + 0.10))


func _add_wall_hanging_herbs(
	hall: Dictionary,
	floor_idx: int,
	wall_side: String,
	hname: String,
	local_pos: Vector3,
	width_m: float,
	height_m: float,
	yaw_deg: float
) -> void:
	var fy: float = _hall_floor_y(hall, floor_idx)
	var side_k: String = R31Kit._normalize_wall_side(wall_side)
	var wgroups: Dictionary = hall.get("wall_groups", {}) as Dictionary
	var parent_grp: Node3D = wgroups.get(side_k, R31Kit._get_floor_parent(hall, floor_idx)) as Node3D

	var g: Node3D = Node3D.new()
	g.name = "Banner_" + hname
	g.position = Vector3(local_pos.x, fy + local_pos.y, local_pos.z)
	g.rotation_degrees.y = yaw_deg
	parent_grp.add_child(g)
	_mats.mark_no_batch(g)

	var bar_y: float = height_m * 0.88
	R31Kit._add_vis_box(g, _mats, "DryRack", Vector3(0.0, bar_y, 0.0), Vector3(width_m, 0.07, 0.07), "timber_beam_dark", 1.0, Color.WHITE, 0.0, false)
	for sgn_b: float in [-1.0, 1.0]:
		R31Kit._add_vis_box(g, _mats, "WallBracket_%d" % int(sgn_b), Vector3(sgn_b * width_m * 0.36, bar_y - 0.04, -0.045), Vector3(0.06, 0.06, 0.09), "timber_beam_dark", 0.8, Color.WHITE, 0.0, false)
	var tints: Array[Color] = [
		Color(0.46, 0.78, 0.36),
		Color(0.74, 0.58, 0.92),
		Color(0.56, 0.82, 0.40),
		Color(0.96, 0.76, 0.36),
	]
	for i: int in range(4):
		var bx: float = lerpf(-width_m * 0.36, width_m * 0.36, float(i) / 3.0)
		var h_len: float = (0.44 + float(i % 2) * 0.12) * (height_m / 0.85)
		var col: Color = tints[i % tints.size()]
		R31Kit._add_vis_box(g, _mats, "HerbStalk_%d" % i, Vector3(bx, bar_y - 0.06 - h_len * 0.35, 0.0), Vector3(0.06, h_len * 0.65, 0.06), "grass_terrace_wheat", 0.8, col, 12.0 * float(i), false)
		R31Kit._add_vis_box(g, _mats, "HerbHead_%d" % i, Vector3(bx, bar_y - 0.08 - h_len * 0.78, 0.0), Vector3(0.14, h_len * 0.36, 0.14), "grass_terrace_wheat", 0.7, col * 0.96, 20.0 * float(i), false)


func _add_tea_cafe_table(
	hall: Dictionary,
	floor_idx: int,
	tname: String,
	local_base: Vector3,
	ci: int
) -> void:
	var fy: float = _hall_floor_y(hall, floor_idx)
	var base: Vector3 = Vector3(local_base.x, fy, local_base.z)
	R31Kit.add_oak_table_set(hall, _mats, floor_idx, tname, base, Vector2(1.42, 0.96), 0.0, false, false)

	# White lace tablecloth runner (proud above 0.80 tabletop -> zero ZF2!)
	R31Kit.add_floor_prop_box(hall, _mats, floor_idx, tname + "_LaceCloth", base + Vector3(0.0, 0.82, 0.0), Vector3(1.18, 0.035, 0.76), "sail_cloth_cream", 1.2, Color(1.04, 1.02, 0.98), 0.0, true, LAYER_SOLID)
	# Tiered pastry stand (brass post + 2 cream tiers + honey cakes)
	R31Kit.add_floor_prop_box(hall, _mats, floor_idx, tname + "_StandPole", base + Vector3(-0.18, 1.02, 0.0), Vector3(0.05, 0.36, 0.05), "wood_oak_furniture", 0.5, Color(1.22, 0.98, 0.45), 0.0, false)
	R31Kit.add_floor_prop_box(hall, _mats, floor_idx, tname + "_TierLo", base + Vector3(-0.18, 0.94, 0.0), Vector3(0.34, 0.03, 0.34), "sail_cloth_cream", 0.6, Color(1.04, 1.02, 0.96), 0.0, false)
	R31Kit.add_floor_prop_box(hall, _mats, floor_idx, tname + "_TierHi", base + Vector3(-0.18, 1.12, 0.0), Vector3(0.24, 0.03, 0.24), "sail_cloth_cream", 0.6, Color(1.04, 1.02, 0.96), 0.0, false)
	R31Kit.add_floor_prop_box(hall, _mats, floor_idx, tname + "_CakeA", base + Vector3(-0.18, 1.00, 0.06), Vector3(0.11, 0.07, 0.11), "plaster_warm_ochre", 0.5, Color(1.16, 0.86, 0.34), 14.0, false)
	R31Kit.add_floor_prop_box(hall, _mats, floor_idx, tname + "_CakeB", base + Vector3(-0.18, 1.18, 0.0), Vector3(0.10, 0.07, 0.10), "awning_red_cream", 0.5, Color(1.08, 0.42, 0.36), -12.0, false)
	R31Kit.add_floor_prop_box(hall, _mats, floor_idx, tname + "_TeaPot", base + Vector3(0.26, 0.92, 0.04), Vector3(0.18, 0.16, 0.18), "roof_slate_blue", 0.6, Color(0.92, 0.98, 1.08), 18.0 * float(ci), false)

	_add_chair(hall, floor_idx, tname + "_ChairW", local_base + Vector3(-0.98, 0.0, 0.0), 90.0, Color(0.94, 0.72, 0.42))
	_add_chair(hall, floor_idx, tname + "_ChairE", local_base + Vector3(0.98, 0.0, 0.0), -90.0, Color(0.94, 0.72, 0.42))
	_hall_record_audit(hall, floor_idx, tname.to_lower(), "furniture", local_base, Vector3(1.42, 0.84, 0.96))


# ---------------------------------------------------------------------------
# 1. grand_tavern — 晨风旅馆与大酒馆 (B1 / 1F / 2F, 24 x 18m)
# ---------------------------------------------------------------------------
func _build_grand_tavern(cmap: Dictionary) -> void:
	var ext_windows: Array[Dictionary] = [
		{"wall": "front", "offset": -7.2, "y": 2.05, "w": 1.85, "h": 1.55},
		{"wall": "front", "offset": -3.8, "y": 2.05, "w": 1.85, "h": 1.55},
		{"wall": "front", "offset":  3.8, "y": 2.05, "w": 1.85, "h": 1.55},
		{"wall": "front", "offset":  7.2, "y": 2.05, "w": 1.85, "h": 1.55},
		{"wall": "front", "offset": -7.2, "y": 5.95, "w": 1.75, "h": 1.45},
		{"wall": "front", "offset":  0.0, "y": 5.95, "w": 1.85, "h": 1.45},
		{"wall": "front", "offset":  7.2, "y": 5.95, "w": 1.75, "h": 1.45},
		{"wall": "back",  "offset": -7.2, "y": 2.05, "w": 1.85, "h": 1.55},
		{"wall": "back",  "offset":  0.0, "y": 2.05, "w": 1.85, "h": 1.55},
		{"wall": "back",  "offset":  7.2, "y": 2.05, "w": 1.85, "h": 1.55},
		{"wall": "back",  "offset": -7.2, "y": 5.95, "w": 1.75, "h": 1.45},
		{"wall": "back",  "offset":  0.0, "y": 5.95, "w": 1.75, "h": 1.45},
		{"wall": "back",  "offset":  7.2, "y": 5.95, "w": 1.75, "h": 1.45},
		{"wall": "left",  "offset": -4.6, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "left",  "offset":  5.6, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "left",  "offset": -4.6, "y": 5.95, "w": 1.70, "h": 1.45},
		{"wall": "left",  "offset":  5.6, "y": 5.95, "w": 1.70, "h": 1.45},
		{"wall": "right", "offset": -5.4, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "right", "offset":  5.6, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "right", "offset": -5.4, "y": 5.95, "w": 1.70, "h": 1.45},
		{"wall": "right", "offset":  5.6, "y": 5.95, "w": 1.70, "h": 1.45},
	]
	var int_windows: Array[Dictionary] = [
		{"wall": "south", "offset": -7.2, "y": 2.05, "w": 1.80, "h": 1.60, "floor_idx": 0},
		{"wall": "south", "offset": -3.8, "y": 2.05, "w": 1.80, "h": 1.60, "floor_idx": 0},
		{"wall": "south", "offset":  3.8, "y": 2.05, "w": 1.80, "h": 1.60, "floor_idx": 0},
		{"wall": "south", "offset":  7.2, "y": 2.05, "w": 1.80, "h": 1.60, "floor_idx": 0},
		{"wall": "north", "offset": -6.8, "y": 2.05, "w": 1.80, "h": 1.60, "floor_idx": 0},
		{"wall": "north", "offset": -1.8, "y": 2.05, "w": 1.80, "h": 1.60, "floor_idx": 0},
		{"wall": "west",  "offset": -4.6, "y": 2.05, "w": 1.80, "h": 1.60, "floor_idx": 0},
		{"wall": "west",  "offset":  5.6, "y": 2.05, "w": 1.80, "h": 1.60, "floor_idx": 0},
		{"wall": "east",  "offset": -5.4, "y": 2.05, "w": 1.80, "h": 1.60, "floor_idx": 0},
		{"wall": "east",  "offset":  5.6, "y": 2.05, "w": 1.80, "h": 1.60, "floor_idx": 0},
		{"wall": "north", "offset": -7.9, "y": 6.25, "w": 1.85, "h": 1.55, "floor_idx": 1},
		{"wall": "north", "offset": -0.1, "y": 6.25, "w": 1.85, "h": 1.55, "floor_idx": 1},
		{"wall": "north", "offset":  7.8, "y": 6.25, "w": 1.85, "h": 1.55, "floor_idx": 1},
		{"wall": "south", "offset": -7.2, "y": 6.25, "w": 1.75, "h": 1.55, "floor_idx": 1},
		{"wall": "south", "offset": -2.4, "y": 6.25, "w": 1.75, "h": 1.55, "floor_idx": 1},
		{"wall": "south", "offset":  2.4, "y": 6.25, "w": 1.75, "h": 1.55, "floor_idx": 1},
		{"wall": "south", "offset":  7.2, "y": 6.25, "w": 1.75, "h": 1.55, "floor_idx": 1},
		{"wall": "west",  "offset": -5.2, "y": 6.25, "w": 1.70, "h": 1.55, "floor_idx": 1},
		{"wall": "west",  "offset":  0.0, "y": 6.25, "w": 1.70, "h": 1.55, "floor_idx": 1},
		{"wall": "west",  "offset":  5.2, "y": 6.25, "w": 1.70, "h": 1.55, "floor_idx": 1},
		{"wall": "east",  "offset": -5.2, "y": 6.25, "w": 1.70, "h": 1.55, "floor_idx": 1},
		{"wall": "east",  "offset":  0.0, "y": 6.25, "w": 1.70, "h": 1.55, "floor_idx": 1},
		{"wall": "east",  "offset":  5.2, "y": 6.25, "w": 1.70, "h": 1.55, "floor_idx": 1},
	]
	var ext_cfg: Dictionary = _merge_contract_cfg(cmap, "grand_tavern", {
		"id": "grand_tavern",
		"name_zh": "晨风旅馆与大酒馆",
		"center": Vector3(-71.0, 9.0, 34.0),
		"face_target_xz": Vector2(0.0, 0.0),
		"ext_size": Vector3(24.0, 8.8, 18.0),
		"floors_count": 3,
		"floor_2f_y": 4.4,
		"wall_tex": "plaster_timber_cream",
		"plinth_tex": "stone_foundation",
		"roof_tex": "roof_terracotta",
		"window_tex": "window_warm_leaded",
		"door_style": "tavern",
		"door_width": 2.8,
		"door_height": 3.0,
		"sign_kind": "tavern",
		"has_chimney": true,
		"chimney_local_xz": Vector2(-10.5, 2.4),
		"has_dormers": true,
		"windows": ext_windows,
	})
	var int_cfg: Dictionary = _merge_contract_cfg(cmap, "grand_tavern", {
		"id": "grand_tavern",
		"name_zh": "晨风旅馆与大酒馆",
		"pocket_origin": Vector3(0.0, -120.0, 0.0),
		"int_size": Vector3(24.0, 9.2, 18.0),
		"floors": [
			{"idx": -1, "code": "B1", "label_zh": "B1 橡木储酒窖", "y_local": -4.2, "ceil_h": 4.0},
			{"idx": 0,  "code": "1F", "label_zh": "1F 酒馆吧台大厅", "y_local": 0.0,  "ceil_h": 4.4},
			{"idx": 1,  "code": "2F", "label_zh": "2F 旅馆客房环廊", "y_local": 4.4,  "ceil_h": 4.4},
		],
		"wall_tex": "plaster_timber_cream",
		"plinth_tex": "stone_foundation",
		"floor_tex": "wood_planks_oak",
		"floor_2f_tex": "wood_planks_oak",
		"basement_wall_tex": "stone_foundation",
		"basement_floor_tex": "plaza_flagstone",
		"roof_rafter_tex": "timber_beam_dark",
		"window_tex": "window_warm_leaded",
		"door_style": "tavern",
		"door_width": 2.8,
		"door_height": 3.0,
		"windows": int_windows,
		"stair_openings": [
			{"floor_idx": 0, "rect_xz": Rect2(-7.45, -5.20, 2.90, 8.05)},
			{"floor_idx": 1, "rect_xz": Rect2(1.20, -5.65, 8.05, 2.90)},
		],
		"atrium_rects": [
			Rect2(-9.60, -2.50, 7.60, 5.00),
		],
	})
	var hall: Dictionary = _register_ext_and_hall(ext_cfg, int_cfg)

	# Staircases: B1 -> 1F (West wing) and 1F -> 2F (NE wing)
	R31Kit.add_interior_staircase(hall, _mats, "TavernB1Stair", -1, 0, Vector3(-6.00, -4.20, 2.60), Vector3(-6.00, 0.0, -5.00), 2.40, 14, "plaza_flagstone", "stone_foundation")
	R31Kit.add_interior_staircase(hall, _mats, "TavernMain2FStair", 0, 1, Vector3(9.00, 0.0, -4.20), Vector3(1.40, 4.40, -4.20), 2.40, 15, "wood_oak_furniture", "timber_beam_dark")

	# Ceiling Chandeliers (Mode B upward view)
	R31Kit.add_ceiling_chandelier(hall, _mats, "TavernChandelierW", Vector3(-5.80, 9.00, 0.0), 1.75, 1.35, 2.5, 16.0)
	R31Kit.add_ceiling_chandelier(hall, _mats, "TavernChandelierE", Vector3(4.20, 9.00, 1.50), 1.65, 1.25, 2.3, 15.0)

	# -----------------------------------------------------------------------
	# Floor B1: 橡木储酒窖 (y = -4.2m)
	# -----------------------------------------------------------------------
	R31Kit.add_floor_rug(hall, _mats, -1, "B1AisleRug", Vector3(-1.30, -4.20, 2.60), Vector2(6.60, 2.80), 0.0, Color(0.24, 0.50, 0.56))
	R31Kit.add_floor_rug(hall, _mats, -1, "B1TasteRug", Vector3(4.40, -4.20, 0.80), Vector2(4.40, 3.80), 0.0, Color(0.74, 0.28, 0.22))

	# 12 Giant Oak Vintage Wine Casks on timber cradles along North, East & West walls
	var cask_idx: int = 0
	for cx: float in [-8.60, -5.80, -3.00, -0.20]:
		_add_wine_cask(hall, -1, "WineCask_N_%d" % cask_idx, Vector3(cx, 0.0, -7.20), 0.0)
		cask_idx += 1
	for cz: float in [-5.40, -2.60, 0.20, 3.00]:
		_add_wine_cask(hall, -1, "WineCask_E_%d" % cask_idx, Vector3(10.20, 0.0, cz), -90.0)
		cask_idx += 1
	for cz2: float in [-5.40, -2.60, 0.20, 3.00]:
		_add_wine_cask(hall, -1, "WineCask_W_%d" % cask_idx, Vector3(-10.20, 0.0, cz2), 90.0)
		cask_idx += 1

	# Oak Bottle Racks on North-East cellar wall
	_add_bottle_cabinet(hall, -1, "CellarBottleRackA", Vector3(4.40, 0.0, -7.80), 3.20, 2.90, 90.0, "tavern")
	_add_bottle_cabinet(hall, -1, "CellarBottleRackB", Vector3(8.00, 0.0, -7.80), 2.80, 2.90, 90.0, "tavern")

	# Cellar Tasting Table, Crates & Kegs
	R31Kit.add_oak_table_set(hall, _mats, -1, "CellarTastingTable", Vector3(4.40, -4.20, 0.80), Vector2(1.80, 0.96), 0.0, true, true)
	_hall_record_audit(hall, -1, "cellar_tasting_table", "furniture", Vector3(4.40, 0.0, 0.80), Vector3(1.80, 0.80, 0.96))
	R31Kit.add_crate_stack(hall, _mats, -1, "CellarLoreCratesW", Vector3(-9.60, -4.20, 6.40), 16.0, "wood_oak_furniture", Color(0.86, 0.78, 0.66))
	R31Kit.add_crate_stack(hall, _mats, -1, "CellarLoreCratesE", Vector3(9.60, -4.20, 6.40), -18.0, "wood_oak_furniture", Color(0.86, 0.78, 0.66))
	R31Kit.add_barrel_cluster(hall, _mats, -1, "CellarKegsSE", Vector3(6.20, -4.20, 6.40), 4, 12.0)
	R31Kit.add_barrel_cluster(hall, _mats, -1, "CellarKegsSW", Vector3(-2.60, -4.20, 6.80), 3, -15.0)
	_hall_record_audit(hall, -1, "cellar_kegs_se", "furniture", Vector3(6.20, 0.0, 6.40), Vector3(1.90, 1.00, 1.80))

	# B1 Warm Lighting: 2 brass table lamps grounded on cask & tasting table + 6 wall sconces + soft bounce fills (0 hanging rods!)
	var b1_fg: Node3D = R31Kit._get_floor_parent(hall, -1)
	R27Props3D.add_3d_lantern(b1_fg, _mats, "CellarCaskLamp", Vector3(-3.00, -4.20 + 1.37, -6.98), 0.28, 0.38, 1.65, false)
	R27Props3D.add_3d_lantern(b1_fg, _mats, "CellarTastingLamp", Vector3(5.08, -4.20 + 0.80, 0.56), 0.28, 0.38, 1.65, false)
	_add_hall_light(hall, -1, "B1WarmFill_NW", Vector3(-3.00, 2.45, -4.60), Color("#FFD284"), 1.75, 12.5, 0.05, 4.2)
	_add_hall_light(hall, -1, "B1WarmFill_NE", Vector3( 3.20, 2.45, -3.60), Color("#FFD284"), 1.75, 12.5, 0.05, 4.4)
	_add_hall_light(hall, -1, "B1WarmFill_SE", Vector3( 5.08, 2.35,  1.20), Color("#FFD284"), 1.75, 12.5, 0.05, 4.0)
	_add_hall_light(hall, -1, "B1WarmFill_SW", Vector3(-2.40, 2.45,  3.80), Color("#FFD284"), 1.75, 12.5, 0.05, 4.6)

	R31Kit.add_floor_wall_sconce(hall, _mats, -1, "north", "B1Sconce_N", Vector3(1.80, -4.20 + 2.35, -8.60), 0.0, 1.85, 12.5)
	R31Kit.add_floor_wall_sconce(hall, _mats, -1, "south", "B1Sconce_S", Vector3(1.80, -4.20 + 2.35, 8.60), 180.0, 1.85, 12.5)
	R31Kit.add_floor_wall_sconce(hall, _mats, -1, "west", "B1Sconce_W", Vector3(-11.60, -4.20 + 2.35, 5.20), 90.0, 1.85, 12.5)
	R31Kit.add_floor_wall_sconce(hall, _mats, -1, "east", "B1Sconce_E", Vector3(11.60, -4.20 + 2.35, 5.20), -90.0, 1.85, 12.5)
	R31Kit.add_floor_wall_sconce(hall, _mats, -1, "west", "B1Sconce_NW", Vector3(-11.60, -4.20 + 2.40, -4.00), 90.0, 1.85, 12.5)
	R31Kit.add_floor_wall_sconce(hall, _mats, -1, "east", "B1Sconce_NE", Vector3(11.60, -4.20 + 2.40, -4.00), -90.0, 1.85, 12.5)

	_add_hall_npc(hall, -1, "tavern_cellar_keeper", "patron_a", "老酒窖管事 巴特", Vector3(4.40, 0.0, -3.60), 0.0, "酒窖管事", "", "", "", [
		"这十二桶十年陈酿黑橡木麦酒是晨风旅馆的镇店之宝，恒温石窖里酒香正浓呢！",
		"旁边木架上按年份归档了王都各地的葡萄佳酿，连老水手格雷都念念不忘。",
	])
	_add_hall_interact(hall, -1, "tavern_cellar_casks", "tavern", "陈年橡木储酒桶阵", "[E] 察看十年陈酿橡木酒桶", Vector3(2.80, 0.0, -5.20), "橡木桶身刻着晨风酒馆建店年份的烙印，轻敲桶壁还能听见沉稳醇厚的回响。")

	# -----------------------------------------------------------------------
	# Floor 1F: 酒馆吧台大厅 (y = 0.0m)
	# -----------------------------------------------------------------------
	R31Kit.add_floor_rug(hall, _mats, 0, "TavernCenterCarpet", Vector3(0.0, 0.0, 3.60), Vector2(2.80, 6.20), 0.0, Color(0.76, 0.24, 0.20))

	# Guardrail around B1 stairwell opening Rect2(-7.45, -5.20, 2.90, 8.05), open at North z = -5.20
	_add_balustrade_run(hall, 0, "B1StairRail_S", Vector3(-7.50, 0.0, 2.90), Vector3(-4.50, 0.0, 2.90), 0.96)
	_add_balustrade_run(hall, 0, "B1StairRail_W", Vector3(-7.50, 0.0, -5.20), Vector3(-7.50, 0.0, 2.90), 0.96)
	_add_balustrade_run(hall, 0, "B1StairRail_E", Vector3(-4.50, 0.0, -5.20), Vector3(-4.50, 0.0, 2.90), 0.96)

	# East Wing Grand Oak Bar Counter & Bottle Cabinet (strictly clear of East window z = +5.6!)
	_add_bottle_cabinet(hall, 0, "TavernBottleCabinet", Vector3(10.95, 0.0, 1.40), 5.20, 3.00, 0.0, "tavern")
	_add_hall_light(hall, 0, "TavernBarWarmLight", Vector3(9.40, 2.65, 1.40), Color("#FFCD74"), 1.85, 11.5, 0.05, 4.2)

	R31Kit.add_counter(hall, _mats, 0, "TavernBarCounterMain", Vector3(8.20, 0.0, 1.20), 5.20, 0.88, 1.06, 90.0, "wood_oak_furniture")
	R31Kit.add_floor_prop_box(hall, _mats, 0, "TavernBarCornerPost", Vector3(8.20, 0.57, 4.28), Vector3(0.96, 1.14, 0.96), "timber_beam_dark", 2.0, Color.WHITE, 0.0, true, LAYER_SOLID)
	R31Kit.add_counter(hall, _mats, 0, "TavernBarCounterReturn", Vector3(9.75, 0.0, 4.28), 2.00, 0.88, 1.06, 0.0, "wood_oak_furniture")
	_hall_record_audit(hall, 0, "tavern_bar_counter", "furniture", Vector3(8.20, 0.0, 1.20), Vector3(1.02, 1.06, 5.34))

	var fg_1f: Node3D = R31Kit._get_floor_parent(hall, 0)
	for mz: float in [-0.70, 1.10, 2.90]:
		R27Props3D.add_3d_beer_mugs(fg_1f, _mats, "BarCounterMugs_%.1f" % mz, Vector3(8.20, 1.06, mz), 0.94, 15.0)
	R27Props3D.add_3d_food_feast(fg_1f, _mats, "BarCounterFeastA", Vector3(8.20, 1.06, 0.20), 0.88, 90.0)
	R27Props3D.add_3d_food_feast(fg_1f, _mats, "BarCounterFeastB", Vector3(8.20, 1.06, 2.15), 0.88, 90.0)

	for sz: float in [-0.80, 0.40, 1.60, 2.80]:
		R31Kit.add_floor_prop_box(hall, _mats, 0, "BarStoolSeat_%.1f" % sz, Vector3(7.05, 0.64, sz), Vector3(0.44, 0.08, 0.44), "wood_oak_furniture", 1.5, Color.WHITE, 0.0, false)
		R31Kit.add_floor_prop_box(hall, _mats, 0, "BarStoolLeg_%.1f" % sz, Vector3(7.05, 0.30, sz), Vector3(0.22, 0.60, 0.22), "timber_beam_dark", 1.5, Color.WHITE, 0.0, false)
		_add_hall_col_cyl(hall, "BarStoolCol_%.1f" % sz, Vector3(7.05, 0.34, sz), 0.25, 0.68, LAYER_SOLID)
	R31Kit.add_barrel_cluster(hall, _mats, 0, "TavernBarrelsSE", Vector3(9.80, 0.0, 6.80), 4, 18.0)

	# West Stone Hearth Fireplace (stopping cleanly at 4.06m below 2F West walkway!)
	var h_omni: OmniLight3D = R31Kit.add_hearth_fireplace(hall, _mats, 0, "TavernWestHearth", Vector3(-10.55, 0.0, 2.40), 90.0, 1.22, 4.06)
	if h_omni != null:
		h_omni.omni_range = 15.0
	var h_flame: Node3D = fg_1f.get_node_or_null("TavernWestHearth/HearthFire3D/FlamePlumes3D") as Node3D
	if h_flame != null:
		_flame_plumes.append({"node": h_flame, "phase": 0.4})
	R27Props3D.add_3d_hearth_kettle(fg_1f, _mats, "TavernHearthKettle", Vector3(-10.22, 0.16, 2.40), false)
	R31Kit.add_weapon_shield_trophy(hall, _mats, "west", "TavernHearthShield", Vector3(-11.50, 2.65, -0.60), 1.05, 1.20, 90.0)
	_hall_record_audit(hall, 0, "tavern_hearth", "furniture", Vector3(-10.55, 0.0, 2.40), Vector3(1.90, 3.60, 2.70))

	R31Kit.add_floor_rug(hall, _mats, 0, "TavernHearthLoungeRug", Vector3(-9.35, 0.0, 2.40), Vector2(2.00, 4.60), 0.0, Color(0.76, 0.34, 0.22))
	_add_chair(hall, 0, "HearthLoungeChair_N", Vector3(-9.35, 0.0, 0.35), -145.0, Color(0.78, 0.28, 0.24))
	_add_chair(hall, 0, "HearthLoungeChair_S", Vector3(-9.35, 0.0, 4.45), -35.0, Color(0.78, 0.28, 0.24))

	# Raised Bard Stage in NW Corner (clear of B1 stair arrival at x=-6.0, z=-5.0..6.15)
	R31Kit.add_floor_prop_box(hall, _mats, 0, "BardStageDeck", Vector3(-9.80, 0.14, -6.70), Vector3(3.30, 0.28, 3.00), "wood_oak_furniture", 2.5, Color.WHITE, 0.0, true, LAYER_WALKABLE)
	R31Kit.add_floor_rug(hall, _mats, 0, "BardStageRug", Vector3(-9.80, 0.28, -6.70), Vector2(2.70, 2.40), 0.0, Color(0.76, 0.24, 0.20))
	R31Kit.add_pennant_banner(hall, _mats, "north", "BardStageBanner", Vector3(-9.80, 1.55, -8.55), 0.92, 1.75, 0.0, "crimson_gold")
	_hall_record_audit(hall, 0, "tavern_bard_stage", "furniture", Vector3(-9.80, 0.0, -6.70), Vector3(3.30, 0.28, 3.00))

	# 6 Oak Banquet Tables (100% clear of B1 & 2F stair paths and central entry aisle)
	var tav_tables: Array = [
		["TavernTable_SW", Vector3(-3.20, 0.0, 5.80)],
		["TavernTable_WS", Vector3(-8.80, 0.0, 6.40)],
		["TavernTable_NW", Vector3(-2.20, 0.0, -6.50)],
		["TavernTable_NE", Vector3( 1.80, 0.0, -7.20)],
		["TavernTable_SE", Vector3( 3.20, 0.0, 5.80)],
		["TavernTable_EC", Vector3( 4.40, 0.0, 2.60)],
	]
	for tb_v: Variant in tav_tables:
		var tb: Array = tb_v as Array
		var tname: String = str(tb[0])
		var tpos: Vector3 = tb[1] as Vector3
		R31Kit.add_oak_table_set(hall, _mats, 0, tname, tpos, Vector2(1.80, 0.94), 0.0, true, true)
		_hall_record_audit(hall, 0, tname.to_lower(), "furniture", tpos, Vector3(1.80, 0.80, 0.94))

	R31Kit.add_floor_wall_sconce(hall, _mats, 0, "north", "Tavern1FSconce_N1", Vector3(-4.20, 2.55, -8.60), 0.0)
	R31Kit.add_floor_wall_sconce(hall, _mats, 0, "north", "Tavern1FSconce_N2", Vector3( 0.70, 2.55, -8.60), 0.0)
	R31Kit.add_floor_wall_sconce(hall, _mats, 0, "south", "Tavern1FSconce_S1", Vector3(-5.50, 2.55,  8.60), 180.0)
	R31Kit.add_floor_wall_sconce(hall, _mats, 0, "south", "Tavern1FSconce_S2", Vector3( 5.50, 2.55,  8.60), 180.0)
	_add_potted_plant(hall, 0, "Tavern1FPlant_SE", Vector3(10.80, 0.0, 7.60), 0.86, -20.0)
	_add_potted_plant(hall, 0, "Tavern1FPlant_SW", Vector3(-10.80, 0.0, 7.60), 0.86, 20.0)

	# 1F Tavern NPCs + Marta 30G Inn Rest
	_add_hall_npc(hall, 0, "marta", "marta", "掌柜 玛尔塔", Vector3(9.60, 0.0, 0.40), -90.0, "innkeeper", "inn_rest", "", "", [
		"欢迎来到三层晨风旅馆与大酒馆！地下橡木酒窖藏着十年黑橡麦酒，二楼三间观景客房也已铺好软床。",
		"想在二楼客房美美歇一晚吗？只要 30G 就能让全队恢复全部生命与魔力！",
	])
	_add_hall_npc(hall, 0, "tavern_bartender", "patron_b", "酒保 雷恩", Vector3(9.60, 0.0, 2.60), -90.0, "酒保", "", "", "", [
		"刚从楼下 B1 橡木储酒窖现打的冰镇黑麦酒，配上烤肉拼盘最是解乏！",
	])
	_add_hall_npc(hall, 0, "tavern_bard", "bard", "吟游诗人 布林", Vector3(-9.80, 0.28, -6.70), 135.0, "bard", "", "", "", [
		"♪ 环山王都四层灯火照着翡翠港湾，晨风酒馆的麦酒暖遍天涯旅人～",
		"走上东北橡木长梯来到二楼环廊，俯瞰壁炉火光、入住雅致客房再惬意不过！",
	])
	_add_hall_npc(hall, 0, "tavern_patron_a", "patron_a", "老水手 格雷", Vector3(-1.80, 0.0, 5.80), -90.0, "patron", "", "", "", [
		"在 0m 海湾水车码头停好船，上来喝一杯暖身麦酒，真是人生一大乐事！",
	])
	_add_hall_interact(hall, 0, "tavern_inn_rest", "tavern_inn_rest", "晨风旅馆休息", "[E] 晨风大酒馆与旅馆休息（30G · 回复全队 HP/MP）", Vector3(6.00, 0.0, 0.40), "", 30)

	# -----------------------------------------------------------------------
	# Floor 2F: 旅馆客房环廊 (y = +4.4m)
	# -----------------------------------------------------------------------
	# Mezzanine atrium balustrade overlooking 1F West hearth & dining hall
	_add_balustrade_run(hall, 1, "AtriumRail_N", Vector3(-9.60, 0.0, -2.50), Vector3(-2.00, 0.0, -2.50), 1.00)
	_add_balustrade_run(hall, 1, "AtriumRail_S", Vector3(-9.60, 0.0,  2.50), Vector3(-2.00, 0.0,  2.50), 1.00)
	_add_balustrade_run(hall, 1, "AtriumRail_W", Vector3(-9.60, 0.0, -2.50), Vector3(-9.60, 0.0,  2.50), 1.00)
	_add_balustrade_run(hall, 1, "AtriumRail_E", Vector3(-2.00, 0.0, -2.50), Vector3(-2.00, 0.0,  2.50), 1.00)

	# Stairwell balustrade around Rect2(1.20, -5.65, 8.05, 2.90) — West arrival (x = +1.20) open!
	_add_balustrade_run(hall, 1, "Stair2FRail_N", Vector3(1.20, 0.0, -5.70), Vector3(9.30, 0.0, -5.70), 1.00)
	_add_balustrade_run(hall, 1, "Stair2FRail_S", Vector3(1.20, 0.0, -2.70), Vector3(9.30, 0.0, -2.70), 1.00)
	_add_balustrade_run(hall, 1, "Stair2FRail_E", Vector3(9.30, 0.0, -5.70), Vector3(9.30, 0.0, -2.70), 1.00)

	# 3 Distinct Furnished Inn Guest Suites along North wing (z in [-8.64, -5.80])
	# Dividing partitions (x = -4.00 and x = +4.00, leaving corridor front clear)
	R31Kit.add_floor_prop_box(hall, _mats, 1, "SuitePartition_W", Vector3(-4.00, 4.40 + 1.35, -7.25), Vector3(0.20, 2.70, 2.75), "plaster_timber_cream", 2.2, Color.WHITE, 0.0, true, LAYER_SOLID)
	R31Kit.add_floor_prop_box(hall, _mats, 1, "SuitePartition_E", Vector3( 4.00, 4.40 + 1.35, -7.25), Vector3(0.20, 2.70, 2.75), "plaster_timber_cream", 2.2, Color.WHITE, 0.0, true, LAYER_SOLID)

	# Front arched entry frames for the 3 suites (z = -5.86, open doorways at x = -8.0, 0.0, +8.0!)
	var suite_specs: Array = [
		["Suite1", -8.00, Color(0.98, 0.90, 0.78), "crimson_gold"],
		["Suite2",  0.00, Color(0.78, 0.88, 0.98), "chapel_blue"],
		["Suite3",  8.00, Color(0.88, 0.96, 0.80), "teal_festival"],
	]
	for ss_v: Variant in suite_specs:
		var ss: Array = ss_v as Array
		var s_tag: String = str(ss[0])
		var sx: float = float(ss[1])
		var q_col: Color = ss[2] as Color
		var b_sty: String = str(ss[3])

		# Partition front piers leaving 2.40m wide central arched entry at sx
		R31Kit.add_floor_prop_box(hall, _mats, 1, s_tag + "_PierL", Vector3(sx - 2.45, 4.40 + 1.35, -5.86), Vector3(2.30, 2.70, 0.20), "plaster_timber_cream", 2.2, Color.WHITE, 0.0, true, LAYER_SOLID)
		R31Kit.add_floor_prop_box(hall, _mats, 1, s_tag + "_PierR", Vector3(sx + 2.45, 4.40 + 1.35, -5.86), Vector3(2.30, 2.70, 0.20), "plaster_timber_cream", 2.2, Color.WHITE, 0.0, true, LAYER_SOLID)
		R31Kit.add_floor_prop_box(hall, _mats, 1, s_tag + "_ArchLintel", Vector3(sx, 4.40 + 2.52, -5.86), Vector3(2.60, 0.36, 0.24), "timber_beam_dark", 2.0, Color.WHITE, 0.0, false)

		R31Kit.add_floor_rug(hall, _mats, 1, s_tag + "_Rug", Vector3(sx, 4.40, -7.15), Vector2(4.40, 2.20), 0.0, q_col * 0.86)
		_add_canopy_bed(hall, 1, s_tag + "_CanopyBed", Vector3(sx - 1.75, 0.0, -7.25), 0.0, q_col)
		_hall_record_audit(hall, 1, s_tag.to_lower() + "_bed", "furniture", Vector3(sx - 1.75, 0.0, -7.25), Vector3(1.48, 2.30, 2.04))

		# Bedside lamp table + desk + chair + luggage chest
		R31Kit.add_floor_prop_box(hall, _mats, 1, s_tag + "_Nightstand", Vector3(sx - 0.45, 4.40 + 0.28, -7.95), Vector3(0.56, 0.56, 0.56), "wood_oak_furniture", 1.5, Color.WHITE, 0.0, true, LAYER_SOLID)
		R27Props3D.add_3d_lantern(R31Kit._get_floor_parent(hall, 1), _mats, s_tag + "_Lamp", Vector3(sx - 0.45, 4.40 + 0.56, -7.95), 0.30, 0.38, 1.55, false)
		R31Kit.add_oak_table_set(hall, _mats, 1, s_tag + "_Desk", Vector3(sx + 1.85, 4.40, -7.40), Vector2(1.45, 0.80), 0.0, false, false)
		_add_chair(hall, 1, s_tag + "_DeskChair", Vector3(sx + 1.85, 0.0, -6.65), 180.0, Color(0.76, 0.28, 0.24))
		R31Kit.add_floor_prop_box(hall, _mats, 1, s_tag + "_Chest", Vector3(sx + 2.95, 4.40 + 0.28, -7.65), Vector3(0.84, 0.56, 0.52), "wood_oak_furniture", 1.4, Color(0.86, 0.72, 0.56), 0.0, true, LAYER_SOLID)
		R31Kit.add_floor_prop_box(hall, _mats, 1, s_tag + "_ChestStrap", Vector3(sx + 2.95, 4.40 + 0.30, -7.65), Vector3(0.14, 0.56, 0.55), "curb_stone", 0.8, Color(0.30, 0.32, 0.36), 0.0, false)
		R31Kit.add_pennant_banner(hall, _mats, "north", s_tag + "_Banner", Vector3(sx - 2.35, 4.40 + 1.45, -8.55), 0.72, 1.40, 0.0, b_sty)
		_add_hall_light(hall, 1, s_tag + "_WarmLight", Vector3(sx, 2.30, -7.10), Color("#FFE0A4"), 1.65, 11.0, 0.04, 3.5)

	# 2F South Mezzanine Overlook Lounge
	R31Kit.add_floor_rug(hall, _mats, 1, "Lounge2F_RugSW", Vector3(-6.20, 4.40, 5.60), Vector2(5.40, 3.20), 0.0, Color(0.76, 0.24, 0.20))
	R31Kit.add_oak_table_set(hall, _mats, 1, "Lounge2F_TeaTable", Vector3(-6.20, 4.40, 5.60), Vector2(1.60, 0.92), 0.0, false, true)
	_add_chair(hall, 1, "Lounge2F_ChairL", Vector3(-7.45, 0.0, 5.60), 90.0, Color(0.78, 0.28, 0.24))
	_add_chair(hall, 1, "Lounge2F_ChairR", Vector3(-4.95, 0.0, 5.60), -90.0, Color(0.78, 0.28, 0.24))
	_add_potted_plant(hall, 1, "Lounge2F_PlantSW", Vector3(-10.80, 0.0, 7.60), 0.88, 25.0)
	_add_potted_plant(hall, 1, "Lounge2F_PlantSE", Vector3(10.80, 0.0, 7.60), 0.88, -25.0)

	R31Kit.add_floor_wall_sconce(hall, _mats, 1, "south", "Tavern2FSconce_SL", Vector3(-4.80, 4.40 + 2.35, 8.60), 180.0)
	R31Kit.add_floor_wall_sconce(hall, _mats, 1, "south", "Tavern2FSconce_SR", Vector3( 4.80, 4.40 + 2.35, 8.60), 180.0)
	R31Kit.add_floor_wall_sconce(hall, _mats, 1, "west", "Tavern2FSconce_W", Vector3(-11.60, 4.40 + 2.35, 2.60), 90.0)
	R31Kit.add_floor_wall_sconce(hall, _mats, 1, "east", "Tavern2FSconce_E", Vector3(11.60, 4.40 + 2.35, 2.60), -90.0)

	_add_hall_npc(hall, 1, "tavern_inn_guest", "villager_f", "旅馆贵客 艾琳", Vector3(-4.95, 0.0, 4.20), 160.0, "房客", "", "", "", [
		"二楼走廊的雕花木栏正好俯瞰一楼壁炉与大厅，三间大床客房宽敞又隔音呢。",
		"推开客房北窗还能远眺山谷和红瓦屋檐，这 30G 的房费真是物超所值！",
	])
	_add_hall_interact(hall, 1, "tavern_2f_bed_inspect", "tavern", "二楼观景客房大床", "[E] 察看天鹅绒篷顶客房", Vector3(-1.40, 0.0, -5.60), "松软鹅绒被叠得整整齐齐，床头铜灯透出暖光，楼下大酒馆的琴声轻轻传上回廊。")


# ---------------------------------------------------------------------------
# 2. hawk_smithy — 霍克武器与防具工坊 (1F / 2F, 20 x 16m)
# ---------------------------------------------------------------------------
func _build_hawk_smithy(cmap: Dictionary) -> void:
	var ext_windows: Array[Dictionary] = [
		{"wall": "front", "offset": -5.4, "y": 2.00, "w": 1.85, "h": 1.55},
		{"wall": "front", "offset":  5.4, "y": 2.00, "w": 1.85, "h": 1.55},
		{"wall": "front", "offset": -5.0, "y": 5.05, "w": 1.65, "h": 1.35},
		{"wall": "front", "offset":  0.0, "y": 5.05, "w": 1.65, "h": 1.35},
		{"wall": "front", "offset":  5.0, "y": 5.05, "w": 1.65, "h": 1.35},
		{"wall": "back",  "offset":  2.4, "y": 2.00, "w": 1.80, "h": 1.55},
		{"wall": "back",  "offset": -4.6, "y": 5.05, "w": 1.65, "h": 1.35},
		{"wall": "back",  "offset":  4.6, "y": 5.05, "w": 1.65, "h": 1.35},
		{"wall": "left",  "offset":  2.0, "y": 2.00, "w": 1.80, "h": 1.55},
		{"wall": "right", "offset":  2.2, "y": 2.00, "w": 1.80, "h": 1.55},
		{"wall": "left",  "offset":  0.0, "y": 5.05, "w": 1.65, "h": 1.35},
		{"wall": "right", "offset":  0.0, "y": 5.05, "w": 1.65, "h": 1.35},
	]
	var int_windows: Array[Dictionary] = [
		{"wall": "south", "offset": -5.8, "y": 2.05, "w": 1.85, "h": 1.60, "floor_idx": 0},
		{"wall": "south", "offset":  5.8, "y": 2.05, "w": 1.85, "h": 1.60, "floor_idx": 0},
		{"wall": "west",  "offset":  2.2, "y": 2.05, "w": 1.80, "h": 1.60, "floor_idx": 0},
		{"wall": "east",  "offset":  2.6, "y": 2.05, "w": 1.80, "h": 1.60, "floor_idx": 0},
		{"wall": "north", "offset": -5.8, "y": 6.25, "w": 1.75, "h": 1.55, "floor_idx": 1},
		{"wall": "north", "offset":  0.0, "y": 6.25, "w": 1.75, "h": 1.55, "floor_idx": 1},
		{"wall": "north", "offset":  5.8, "y": 6.25, "w": 1.75, "h": 1.55, "floor_idx": 1},
		{"wall": "south", "offset": -5.8, "y": 6.25, "w": 1.75, "h": 1.55, "floor_idx": 1},
		{"wall": "south", "offset":  0.0, "y": 6.25, "w": 1.75, "h": 1.55, "floor_idx": 1},
		{"wall": "south", "offset":  5.8, "y": 6.25, "w": 1.75, "h": 1.55, "floor_idx": 1},
		{"wall": "west",  "offset": -3.8, "y": 6.25, "w": 1.75, "h": 1.55, "floor_idx": 1},
		{"wall": "west",  "offset":  3.8, "y": 6.25, "w": 1.75, "h": 1.55, "floor_idx": 1},
		{"wall": "east",  "offset": -3.8, "y": 6.25, "w": 1.75, "h": 1.55, "floor_idx": 1},
		{"wall": "east",  "offset":  3.8, "y": 6.25, "w": 1.75, "h": 1.55, "floor_idx": 1},
	]
	var ext_cfg: Dictionary = _merge_contract_cfg(cmap, "hawk_smithy", {
		"id": "hawk_smithy",
		"name_zh": "霍克武器与防具工坊",
		"center": Vector3(-74.0, 9.0, -25.0),
		"face_target_xz": Vector2(0.0, 0.0),
		"ext_size": Vector3(18.0, 6.8, 14.0),
		"floors_count": 2,
		"floor_2f_y": 3.5,
		"wall_tex": "stone_foundation",
		"plinth_tex": "stone_foundation",
		"roof_tex": "roof_slate_blue",
		"window_tex": "window_warm_leaded",
		"door_style": "smithy",
		"door_width": 2.8,
		"door_height": 3.0,
		"sign_kind": "smithy",
		"has_chimney": true,
		"chimney_local_xz": Vector2(-5.5, -5.2),
		"has_dormers": true,
		"windows": ext_windows,
	})
	var int_cfg: Dictionary = _merge_contract_cfg(cmap, "hawk_smithy", {
		"id": "hawk_smithy",
		"name_zh": "霍克武器与防具工坊",
		"pocket_origin": Vector3(120.0, -120.0, 0.0),
		"int_size": Vector3(20.0, 8.8, 16.0),
		"floors": [
			{"idx": 0, "code": "1F", "label_zh": "1F 重型锻造车间", "y_local": 0.0, "ceil_h": 4.4},
			{"idx": 1, "code": "2F", "label_zh": "2F 骑士兵甲陈列厅", "y_local": 4.4, "ceil_h": 4.2},
		],
		"wall_tex": "stone_foundation",
		"plinth_tex": "stone_foundation",
		"floor_tex": "plaza_flagstone",
		"floor_2f_tex": "wood_planks_oak",
		"roof_rafter_tex": "timber_beam_dark",
		"window_tex": "window_warm_leaded",
		"door_style": "smithy",
		"door_width": 2.8,
		"door_height": 3.0,
		"windows": int_windows,
		"stair_openings": [
			{"floor_idx": 1, "rect_xz": Rect2(-0.85, -6.25, 8.30, 2.90)},
		],
	})
	var hall: Dictionary = _register_ext_and_hall(ext_cfg, int_cfg)

	R31Kit.add_interior_staircase(hall, _mats, "SmithyIronOakStair", 0, 1, Vector3(7.20, 0.0, -4.80), Vector3(-0.60, 4.40, -4.80), 2.40, 15, "wood_oak_furniture", "timber_beam_dark")
	R31Kit.add_ceiling_chandelier(hall, _mats, "SmithyChandelierW", Vector3(-4.80, 8.60, 0.80), 1.65, 1.25, 2.3, 15.0)
	R31Kit.add_ceiling_chandelier(hall, _mats, "SmithyChandelierE", Vector3( 4.60, 8.60, 0.80), 1.65, 1.25, 2.3, 15.0)

	# -----------------------------------------------------------------------
	# Floor 1F: 重型锻造车间 (y = 0.0m)
	# -----------------------------------------------------------------------
	var fg_1f: Node3D = R31Kit._get_floor_parent(hall, 0)
	var forge_omni: OmniLight3D = R31Kit.add_hearth_fireplace(hall, _mats, 0, "HawkForgeHearth", Vector3(-6.40, 0.0, -6.20), 0.0, 1.24, 4.08)
	if forge_omni != null:
		forge_omni.light_color = Color("#FF7D2A")
		forge_omni.omni_range = 14.0
	var f_flame: Node3D = fg_1f.get_node_or_null("HawkForgeHearth/HearthFire3D/FlamePlumes3D") as Node3D
	if f_flame != null:
		_flame_plumes.append({"node": f_flame, "phase": 0.9})
	_hall_record_audit(hall, 0, "smithy_forge_hearth", "furniture", Vector3(-6.40, 0.0, -6.20), Vector3(2.70, 3.60, 1.95))

	# Animated Bellows beside forge
	R31Kit.add_floor_prop_box(hall, _mats, 0, "ForgeBellowsFrame", Vector3(-8.55, 0.38, -4.90), Vector3(0.84, 0.76, 1.08), "timber_beam_dark", 1.8, Color.WHITE, 22.0, true, LAYER_SOLID)
	var bellows_top: MeshInstance3D = R31Kit.add_floor_prop_box(hall, _mats, 0, "ForgeBellowsBag", Vector3(-8.52, 0.90, -4.90), Vector3(0.68, 0.22, 0.92), "tavern_wood_wainscot", 1.5, Color(0.84, 0.56, 0.36), 22.0, true, LAYER_SOLID)
	_bellows_boards.append({"node": bellows_top, "base_y": 0.90, "phase": 0.0})

	# Heavy Steel Anvil on Oak Stump + Quenching Trough & Barrel
	R31Kit.add_floor_prop_box(hall, _mats, 0, "AnvilA_Stump", Vector3(-5.20, 0.28, -2.50), Vector3(0.68, 0.56, 0.68), "timber_beam_dark", 1.6, Color.WHITE, 14.0, true, LAYER_SOLID)
	R31Kit.add_floor_prop_box(hall, _mats, 0, "AnvilA_Body", Vector3(-5.20, 0.76, -2.50), Vector3(0.90, 0.40, 0.48), "curb_stone", 1.4, Color(0.32, 0.35, 0.40), 14.0, true, LAYER_SOLID)
	R31Kit.add_floor_prop_box(hall, _mats, 0, "AnvilA_Horn", Vector3(-4.62, 0.81, -2.64), Vector3(0.28, 0.18, 0.24), "curb_stone", 1.2, Color(0.38, 0.42, 0.48), 14.0, false)
	_hall_record_audit(hall, 0, "smithy_anvil_a", "furniture", Vector3(-5.20, 0.0, -2.50), Vector3(0.90, 0.96, 0.68))

	R31Kit.add_floor_prop_box(hall, _mats, 0, "QuenchTrough_Body", Vector3(-7.80, 0.42, -2.30), Vector3(1.36, 0.84, 0.78), "wood_oak_furniture", 1.6, Color(0.82, 0.72, 0.60), 8.0, true, LAYER_SOLID)
	R31Kit.add_floor_prop_box(hall, _mats, 0, "QuenchTrough_Water", Vector3(-7.80, 0.86, -2.30), Vector3(1.22, 0.04, 0.64), "water_stone_moss", 1.0, Color(0.28, 0.68, 0.74), 8.0, false)
	R31Kit.add_barrel_cluster(hall, _mats, 0, "SmithyQuenchBarrel", Vector3(-8.20, 0.0, -0.50), 2, 14.0)

	# Dark Coal Crates & Iron Ingot Pallet (NO fruit crates!)
	R31Kit.add_crate_stack(hall, _mats, 0, "SmithyCoalCrates", Vector3(-8.20, 0.0, 5.20), 16.0, "timber_beam_dark", Color(0.42, 0.40, 0.42))
	R31Kit.add_floor_prop_box(hall, _mats, 0, "SmithyIngotPallet", Vector3(-8.20, 0.14, 2.20), Vector3(1.04, 0.28, 1.04), "wood_oak_furniture", 1.5, Color.WHITE, 0.0, true, LAYER_SOLID)
	for ii: int in range(3):
		R31Kit.add_floor_prop_box(hall, _mats, 0, "IronIngotLo_%d" % ii, Vector3(-8.20, 0.37, 1.92 + float(ii) * 0.28), Vector3(0.76, 0.18, 0.18), "curb_stone", 0.8, Color(0.45, 0.50, 0.58), 0.0, true, LAYER_SOLID)
	for ij: int in range(2):
		R31Kit.add_floor_prop_box(hall, _mats, 0, "IronIngotHi_%d" % ij, Vector3(-8.20, 0.55, 2.06 + float(ij) * 0.28), Vector3(0.72, 0.18, 0.18), "curb_stone", 0.8, Color(0.52, 0.58, 0.66), 6.0, true, LAYER_SOLID)

	# East Wing Sales Counter, Hawk & Weapon/Armor Display
	R31Kit.add_counter(hall, _mats, 0, "SmithySalesCounter", Vector3(4.80, 0.0, 2.80), 3.60, 0.86, 1.02, 90.0, "wood_oak_furniture")
	R31Kit.add_floor_prop_box(hall, _mats, 0, "SmithyCounterSword", Vector3(4.80, 1.06, 2.35), Vector3(0.14, 0.08, 0.76), "curb_stone", 0.6, Color(0.95, 0.98, 1.04), 18.0, false)
	R27Props3D.add_3d_lantern(fg_1f, _mats, "SmithyCounterLamp", Vector3(4.80, 1.02, 3.65), 0.32, 0.42, 1.50, false)
	_hall_record_audit(hall, 0, "smithy_sales_counter", "furniture", Vector3(4.80, 0.0, 2.80), Vector3(1.00, 1.02, 3.74))

	_add_weapon_display_rack(hall, 0, "Smithy1FRackE", Vector3(8.80, 0.0, 0.0), 2.80, 0.0)
	_add_armor_pedestal(hall, 0, "Smithy1FArmorSE", Vector3(8.50, 0.0, 5.80), -35.0, Color(0.84, 0.88, 0.96))

	R31Kit.add_floor_wall_sconce(hall, _mats, 0, "south", "Smithy1FSconce_SL", Vector3(-3.40, 2.55, 7.60), 180.0)
	R31Kit.add_floor_wall_sconce(hall, _mats, 0, "south", "Smithy1FSconce_SR", Vector3( 3.40, 2.55, 7.60), 180.0)
	R31Kit.add_floor_wall_sconce(hall, _mats, 0, "west", "Smithy1FSconce_W", Vector3(-9.60, 2.55, -1.20), 90.0)
	R31Kit.add_floor_wall_sconce(hall, _mats, 0, "east", "Smithy1FSconce_E", Vector3( 9.60, 2.55, -1.20), -90.0)

	_add_hall_npc(hall, 0, "hawk", "hawk", "铁匠 霍克", Vector3(6.40, 0.0, 2.80), -90.0, "武器店老板", "weapon_shop", "hawk_forge", "hawk_forge_talk")
	_add_hall_npc(hall, 0, "smithy_apprentice", "guard_rain", "锻造见习骑士 卡尔", Vector3(-4.20, 0.0, 1.00), 155.0, "见习骑士", "", "", "", [
		"风箱鼓起高炉烈焰，主铁砧上刚淬火的骑士长剑与风钢甲正泛着寒光呢！",
		"顺着北侧铁木楼梯上二楼，还有四具传世骑士甲胄和晨风神兵设计蓝图供您检阅！",
	])
	_add_hall_shop(hall, 0, "hawk_forge", "霍克风钢锻造工坊", "霍克武器与防具工坊", "weapon_shop", "weapon", "hawk", Vector3(3.20, 0.0, 2.80), 90.0, "[E] 霍克武器与防具工坊 · 锻造装备")

	# -----------------------------------------------------------------------
	# Floor 2F: 骑士兵甲陈列厅与蓝图室 (y = +4.4m)
	# -----------------------------------------------------------------------
	# Guardrail around stair opening Rect2(-0.85, -6.25, 8.30, 2.90) — West (x = -0.85) open!
	_add_balustrade_run(hall, 1, "Smithy2FRail_N", Vector3(-0.85, 0.0, -6.30), Vector3(7.50, 0.0, -6.30), 1.00)
	_add_balustrade_run(hall, 1, "Smithy2FRail_S", Vector3(-0.85, 0.0, -3.30), Vector3(7.50, 0.0, -3.30), 1.00)
	_add_balustrade_run(hall, 1, "Smithy2FRail_E", Vector3( 7.50, 0.0, -6.30), Vector3(7.50, 0.0, -3.30), 1.00)

	# Crimson Carpet Display Gallery
	R31Kit.add_floor_rug(hall, _mats, 1, "ArmoryCarpetMain", Vector3(0.40, 4.40, 2.80), Vector2(9.40, 3.80), 0.0, Color(0.80, 0.22, 0.20))
	R31Kit.add_floor_rug(hall, _mats, 1, "ArmoryCarpetWest", Vector3(-6.40, 4.40, 0.60), Vector2(4.00, 9.20), 0.0, Color(0.80, 0.22, 0.20))

	# 4 Knight Armor Pedestals (clear of West windows at z = -3.8 and +3.8)
	_add_armor_pedestal(hall, 1, "Armory2FPedestal_1", Vector3(-7.60, 0.0, -1.60),  90.0, Color(0.84, 0.90, 0.98))
	_add_armor_pedestal(hall, 1, "Armory2FPedestal_2", Vector3(-7.60, 0.0,  1.40),  90.0, Color(0.94, 0.88, 0.72))
	_add_armor_pedestal(hall, 1, "Armory2FPedestal_3", Vector3(-7.60, 0.0,  5.60),  55.0, Color(0.84, 0.90, 0.98))
	_add_armor_pedestal(hall, 1, "Armory2FPedestal_4", Vector3( 7.60, 0.0,  5.60), -55.0, Color(0.96, 0.90, 0.68))

	# Wall-mounted Masterwork Sword & Shield Trophies (clear of all 2F windows!)
	R31Kit.add_weapon_shield_trophy(hall, _mats, "north", "Armory2FShield_NL", Vector3(-2.90, 4.40 + 2.05, -7.53), 1.05, 1.22, 0.0)
	R31Kit.add_weapon_shield_trophy(hall, _mats, "north", "Armory2FShield_NR", Vector3( 2.90, 4.40 + 2.05, -7.53), 1.05, 1.22, 0.0)
	R31Kit.add_weapon_shield_trophy(hall, _mats, "west",  "Armory2FShield_WC", Vector3(-9.53, 4.40 + 2.05,  0.00), 1.05, 1.22, 90.0)
	R31Kit.add_pennant_banner(hall, _mats, "south", "Armory2FBanner_SL", Vector3(-2.90, 4.40 + 1.85, 7.55), 0.82, 1.65, 180.0, "crimson_gold")
	R31Kit.add_pennant_banner(hall, _mats, "south", "Armory2FBanner_SR", Vector3( 2.90, 4.40 + 1.85, 7.55), 0.82, 1.65, 180.0, "crimson_gold")

	# Master Drafting Table with Windbell Sword Blueprints
	R31Kit.add_oak_table_set(hall, _mats, 1, "DraftingTable2F", Vector3(4.40, 4.40, 1.20), Vector2(2.30, 1.15), 0.0, false, false)
	R31Kit.add_floor_prop_box(hall, _mats, 1, "BlueprintParchment", Vector3(4.20, 4.40 + 0.82, 1.20), Vector3(1.16, 0.04, 0.78), "bounty_board_parchment", 1.2, Color(0.96, 0.98, 1.04), -6.0, true, LAYER_SOLID)
	R31Kit.add_floor_prop_box(hall, _mats, 1, "BlueprintSwordSketch", Vector3(4.20, 4.40 + 0.855, 1.20), Vector3(0.68, 0.03, 0.12), "roof_slate_blue", 0.6, Color(0.32, 0.62, 0.92), 18.0, true, LAYER_SOLID)
	R31Kit.add_floor_prop_box(hall, _mats, 1, "BlueprintCalipers", Vector3(4.95, 4.40 + 0.84, 1.05), Vector3(0.24, 0.06, 0.16), "wood_oak_furniture", 0.5, Color(1.22, 0.98, 0.46), 32.0, false)
	R27Props3D.add_3d_lantern(R31Kit._get_floor_parent(hall, 1), _mats, "DraftingLamp2F", Vector3(5.25, 4.40 + 0.80, 1.50), 0.30, 0.38, 1.55, false)
	_add_chair(hall, 1, "DraftingStool2F", Vector3(4.40, 0.0, 2.15), 180.0, Color(0.76, 0.28, 0.24))
	_hall_record_audit(hall, 1, "smithy_2f_drafting_table", "furniture", Vector3(4.40, 0.0, 1.20), Vector3(2.30, 0.88, 1.15))

	# Weapon Display Racks (clear of 2F East windows z = ±3.8 & North windows x = -5.8, 0.0, +5.8)
	_add_weapon_display_rack(hall, 1, "Armory2FRackE", Vector3(8.80, 0.0, 0.0), 3.20, 0.0)
	_add_weapon_display_rack(hall, 1, "Armory2FRackNW", Vector3(-3.20, 0.0, -6.90), 2.40, -90.0)

	R31Kit.add_floor_wall_sconce(hall, _mats, 1, "south", "Smithy2FSconce_SL", Vector3(-2.90, 4.40 + 2.35, 7.60), 180.0)
	R31Kit.add_floor_wall_sconce(hall, _mats, 1, "south", "Smithy2FSconce_SR", Vector3( 2.90, 4.40 + 2.35, 7.60), 180.0)

	_add_hall_npc(hall, 1, "smithy_armorer", "patron_b", "王都甲胄匠师 格伦", Vector3(2.50, 0.0, 2.35), 45.0, "兵甲匠师", "", "", "", [
		"长红毯两侧陈列着四具风铃骑士团制式板甲，桌上铺着全新的风铃圣剑锻造蓝图呢！",
		"等收集齐北门外的星铁矿石，霍克师傅就能按这张蓝图为您锻造出传世神兵！",
	])
	_add_hall_interact(hall, 1, "smithy_2f_blueprints", "tavern", "风铃长剑锻造蓝图桌", "[E] 察看风铃长剑锻造蓝图", Vector3(2.80, 0.0, 1.20), "蓝图上细致绘着风钢剑脊的淬火纹路与黄铜护手配重比例，旁侧还放着精密游标卡尺。")


# ---------------------------------------------------------------------------
# 3. alchemy_atelier — 星露道具与炼金杂货馆 (1F / 2F, 20 x 16m)
# ---------------------------------------------------------------------------
func _build_alchemy_atelier(cmap: Dictionary) -> void:
	var ext_windows: Array[Dictionary] = [
		{"wall": "front", "offset": -5.4, "y": 2.00, "w": 1.85, "h": 1.55},
		{"wall": "front", "offset":  5.4, "y": 2.00, "w": 1.85, "h": 1.55},
		{"wall": "front", "offset": -5.0, "y": 5.05, "w": 1.65, "h": 1.35},
		{"wall": "front", "offset":  0.0, "y": 5.05, "w": 1.65, "h": 1.35},
		{"wall": "front", "offset":  5.0, "y": 5.05, "w": 1.65, "h": 1.35},
		{"wall": "back",  "offset": -4.8, "y": 2.00, "w": 1.80, "h": 1.55},
		{"wall": "back",  "offset":  4.8, "y": 2.00, "w": 1.80, "h": 1.55},
		{"wall": "back",  "offset": -4.6, "y": 5.05, "w": 1.65, "h": 1.35},
		{"wall": "back",  "offset":  4.6, "y": 5.05, "w": 1.65, "h": 1.35},
		{"wall": "left",  "offset":  2.0, "y": 2.00, "w": 1.80, "h": 1.55},
		{"wall": "right", "offset":  2.0, "y": 2.00, "w": 1.80, "h": 1.55},
		{"wall": "left",  "offset":  0.0, "y": 5.05, "w": 1.65, "h": 1.35},
		{"wall": "right", "offset": -2.6, "y": 5.05, "w": 1.80, "h": 1.45},
		{"wall": "right", "offset":  2.6, "y": 5.05, "w": 1.80, "h": 1.45},
	]
	var int_windows: Array[Dictionary] = [
		{"wall": "south", "offset": -5.6, "y": 2.05, "w": 1.80, "h": 1.60, "floor_idx": 0},
		{"wall": "south", "offset":  5.6, "y": 2.05, "w": 1.80, "h": 1.60, "floor_idx": 0},
		{"wall": "north", "offset": -5.8, "y": 2.05, "w": 1.75, "h": 1.60, "floor_idx": 0},
		{"wall": "west",  "offset":  2.4, "y": 2.05, "w": 1.80, "h": 1.60, "floor_idx": 0},
		{"wall": "east",  "offset":  0.0, "y": 2.05, "w": 1.80, "h": 1.60, "floor_idx": 0},
		{"wall": "north", "offset": -5.8, "y": 6.30, "w": 1.80, "h": 1.70, "floor_idx": 1},
		{"wall": "north", "offset":  0.0, "y": 6.30, "w": 1.80, "h": 1.70, "floor_idx": 1},
		{"wall": "north", "offset":  5.8, "y": 6.30, "w": 1.80, "h": 1.70, "floor_idx": 1},
		{"wall": "south", "offset": -5.8, "y": 6.30, "w": 1.80, "h": 1.70, "floor_idx": 1},
		{"wall": "south", "offset":  0.0, "y": 6.30, "w": 1.80, "h": 1.70, "floor_idx": 1},
		{"wall": "south", "offset":  5.8, "y": 6.30, "w": 1.80, "h": 1.70, "floor_idx": 1},
		{"wall": "west",  "offset": -3.8, "y": 6.30, "w": 1.80, "h": 1.70, "floor_idx": 1},
		{"wall": "west",  "offset":  3.8, "y": 6.30, "w": 1.80, "h": 1.70, "floor_idx": 1},
		{"wall": "east",  "offset": -3.6, "y": 6.30, "w": 2.05, "h": 1.85, "floor_idx": 1},
		{"wall": "east",  "offset":  0.0, "y": 6.30, "w": 2.05, "h": 1.85, "floor_idx": 1},
		{"wall": "east",  "offset":  3.6, "y": 6.30, "w": 2.05, "h": 1.85, "floor_idx": 1},
	]
	var ext_cfg: Dictionary = _merge_contract_cfg(cmap, "alchemy_atelier", {
		"id": "alchemy_atelier",
		"name_zh": "星露道具与炼金杂货馆",
		"center": Vector3(76.0, 9.0, 20.0),
		"face_target_xz": Vector2(0.0, 0.0),
		"ext_size": Vector3(18.0, 6.8, 14.0),
		"floors_count": 2,
		"floor_2f_y": 3.5,
		"wall_tex": "plaster_sage_trim",
		"plinth_tex": "stone_foundation",
		"roof_tex": "roof_slate_blue",
		"window_tex": "window_warm_leaded",
		"door_style": "cottage",
		"door_width": 2.6,
		"door_height": 2.8,
		"sign_kind": "alchemy",
		"has_chimney": true,
		"chimney_local_xz": Vector2(5.2, -5.2),
		"has_dormers": true,
		"windows": ext_windows,
	})
	var int_cfg: Dictionary = _merge_contract_cfg(cmap, "alchemy_atelier", {
		"id": "alchemy_atelier",
		"name_zh": "星露道具与炼金杂货馆",
		"pocket_origin": Vector3(240.0, -120.0, 0.0),
		"int_size": Vector3(20.0, 8.8, 16.0),
		"floors": [
			{"idx": 0, "code": "1F", "label_zh": "1F 旅人杂货药水铺", "y_local": 0.0, "ceil_h": 4.4},
			{"idx": 1, "code": "2F", "label_zh": "2F 蒸馏实验室与温房", "y_local": 4.4, "ceil_h": 4.2},
		],
		"wall_tex": "plaster_sage_trim",
		"plinth_tex": "stone_foundation",
		"floor_tex": "wood_planks_oak",
		"floor_2f_tex": "wood_planks_oak",
		"roof_rafter_tex": "timber_beam_dark",
		"window_tex": "window_warm_leaded",
		"door_style": "cottage",
		"door_width": 2.6,
		"door_height": 2.8,
		"windows": int_windows,
		"stair_openings": [
			{"floor_idx": 1, "rect_xz": Rect2(-0.85, -6.25, 8.30, 2.90)},
		],
	})
	var hall: Dictionary = _register_ext_and_hall(ext_cfg, int_cfg)

	R31Kit.add_interior_staircase(hall, _mats, "AtelierOakStair", 0, 1, Vector3(7.20, 0.0, -4.80), Vector3(-0.60, 4.40, -4.80), 2.40, 15, "wood_oak_furniture", "timber_beam_dark")
	R31Kit.add_ceiling_chandelier(hall, _mats, "AtelierChandelierW", Vector3(-4.80, 8.60, 0.80), 1.65, 1.25, 2.3, 15.0)
	R31Kit.add_ceiling_chandelier(hall, _mats, "AtelierChandelierE", Vector3( 4.80, 8.60, 0.80), 1.65, 1.25, 2.3, 15.0)

	# -----------------------------------------------------------------------
	# Floor 1F: 旅人杂货药水铺 (y = 0.0m)
	# -----------------------------------------------------------------------
	var fg_1f: Node3D = R31Kit._get_floor_parent(hall, 0)
	R31Kit.add_floor_rug(hall, _mats, 0, "Atelier1FRugL", Vector3(-4.80, 0.0, 1.20), Vector2(4.60, 5.40), 0.0, Color(0.22, 0.44, 0.62))
	R31Kit.add_floor_rug(hall, _mats, 0, "Atelier1FRugR", Vector3( 4.80, 0.0, 1.80), Vector2(4.40, 5.00), 0.0, Color(0.86, 0.44, 0.24))

	# Left Apothecary Potion & Item Shop Counter
	R31Kit.add_counter(hall, _mats, 0, "AlchemyItemCounter", Vector3(-3.80, 0.0, 1.40), 3.60, 0.86, 1.00, 90.0, "wood_oak_furniture")
	R31Kit.add_floor_prop_box(hall, _mats, 0, "AlchemyMortarBowl", Vector3(-3.80, 1.08, 0.60), Vector3(0.28, 0.16, 0.28), "curb_stone", 0.6, Color(0.88, 0.88, 0.86), 0.0, false)
	R31Kit.add_floor_prop_box(hall, _mats, 0, "AlchemyPestle", Vector3(-3.76, 1.20, 0.64), Vector3(0.07, 0.20, 0.07), "wood_oak_furniture", 0.5, Color.WHITE, 24.0, false)
	R31Kit.add_floor_prop_box(hall, _mats, 0, "AlchemyCounterFlaskA", Vector3(-3.80, 1.15, 1.55), Vector3(0.20, 0.30, 0.20), "plaster_sage_trim", 0.6, Color(0.42, 1.08, 0.76), 15.0, false, LAYER_SOLID, 0.85)
	R31Kit.add_floor_prop_box(hall, _mats, 0, "AlchemyCounterFlaskB", Vector3(-3.80, 1.13, 2.15), Vector3(0.18, 0.26, 0.18), "plaster_warm_ochre", 0.6, Color(1.18, 0.92, 0.36), -12.0, false, LAYER_SOLID, 0.75)
	R27Props3D.add_3d_lantern(fg_1f, _mats, "AlchemyCounterLamp", Vector3(-3.80, 1.00, 2.85), 0.30, 0.38, 1.50, false)
	_hall_record_audit(hall, 0, "alchemy_1f_item_counter", "furniture", Vector3(-3.80, 0.0, 1.40), Vector3(1.00, 1.00, 3.74))

	# Right Windbell Curio & Travel Gear Counter
	R31Kit.add_counter(hall, _mats, 0, "AtelierCurioCounter", Vector3(4.40, 0.0, 2.20), 3.20, 0.86, 0.98, -90.0, "wood_oak_furniture")
	R31Kit.add_floor_prop_box(hall, _mats, 0, "CurioDisplayBellA", Vector3(4.40, 1.13, 1.50), Vector3(0.24, 0.30, 0.24), "wood_oak_furniture", 0.7, Color(1.22, 0.96, 0.44), 12.0, false)
	R31Kit.add_floor_prop_box(hall, _mats, 0, "CurioDisplayCharmB", Vector3(4.40, 1.12, 2.25), Vector3(0.28, 0.26, 0.28), "tapestry_windbell", 0.8, Color(0.56, 1.08, 0.92), -14.0, false)
	R27Props3D.add_3d_lantern(fg_1f, _mats, "CurioCounterLamp", Vector3(4.40, 0.98, 3.25), 0.30, 0.38, 1.45, false)
	_hall_record_audit(hall, 0, "alchemy_1f_curio_counter", "furniture", Vector3(4.40, 0.0, 2.20), Vector3(1.00, 0.98, 3.34))

	# Apothecary Bottle Cabinets & Shelves (clear of all 1F windows!)
	_add_bottle_cabinet(hall, 0, "Alchemy1FBottleCabW", Vector3(-8.95, 0.0, -2.80), 4.00, 2.95, 180.0, "alchemy")
	R31Kit.add_bookshelf(hall, _mats, 0, "Alchemy1FShelfN", Vector3(-2.40, 0.0, -7.25), 2.80, 2.60, 0.0)
	R31Kit.add_bookshelf(hall, _mats, 0, "Alchemy1FShelfW", Vector3(-8.95, 0.0, 5.20), 2.20, 2.50, 90.0)
	R31Kit.add_crate_stack(hall, _mats, 0, "Alchemy1FHerbCratesW", Vector3(-7.40, 0.0, 6.00), 14.0, "wood_oak_furniture", Color(0.84, 0.92, 0.80))
	R31Kit.add_crate_stack(hall, _mats, 0, "Alchemy1FPackCratesE", Vector3(8.00, 0.0, 5.80), -18.0, "wood_oak_furniture", Color(0.92, 0.84, 0.72))
	_add_potted_plant(hall, 0, "Alchemy1FPlant_SE", Vector3(8.60, 0.0, -0.60), 0.84, -35.0)
	_add_potted_plant(hall, 0, "Alchemy1FPlant_SW", Vector3(-8.40, 0.0, -6.40), 0.84, 25.0)

	R31Kit.add_floor_wall_sconce(hall, _mats, 0, "south", "Alchemy1FSconce_SL", Vector3(-3.30, 2.55, 7.60), 180.0)
	R31Kit.add_floor_wall_sconce(hall, _mats, 0, "south", "Alchemy1FSconce_SR", Vector3( 3.30, 2.55, 7.60), 180.0)
	R31Kit.add_floor_wall_sconce(hall, _mats, 0, "east", "Alchemy1FSconce_E", Vector3( 9.60, 2.55, -1.20), -90.0)

	_add_hall_npc(hall, 0, "atelier_shopkeeper", "villager_f", "药水店主 芙琳", Vector3(-5.30, 0.0, 1.40), 90.0, "道具店老板", "item_shop", "item_alchemy", "alchemy_talk", [
		"欢迎来到星露道具与炼金杂货馆！一楼陈列着旅人常用的治疗草药、魔力以太与风铃护符。",
		"踏上东北角橡木楼梯前往二楼，赛琳大师正在蒸馏室与阳光草药温房亲自调和高阶圣露呢！",
	])
	_add_hall_npc(hall, 0, "bell_artisan", "merchant", "风铃匠 露娜", Vector3(5.80, 0.0, 2.20), -90.0, "风铃奇珍馆匠师", "item_shop", "windbell_craft_shop", "craft_talk", [
		"柜台上的风铃护符和旅途补给都是晨风镇工坊现制的，带上它们冒险准没错！",
	])
	_add_hall_shop(hall, 0, "item_alchemy", "星露旅人杂货药水铺", "星露道具与炼金杂货馆", "item_shop", "item", "atelier_shopkeeper", Vector3(-2.20, 0.0, 1.40), -90.0, "[E] 星露药水杂货铺 · 回复药水与旅人补给")
	_add_hall_shop(hall, 0, "windbell_craft_shop", "风铃奇珍工坊", "风铃奇珍馆 · 护符与手工艺品", "item_shop", "item", "bell_artisan", Vector3(2.80, 0.0, 2.20), 90.0, "[E] 风铃奇珍馆 · 护符与旅途杂货")

	# -----------------------------------------------------------------------
	# Floor 2F: 炼金蒸馏室与阳光草药温房 (y = +4.4m)
	# -----------------------------------------------------------------------
	_add_balustrade_run(hall, 1, "Atelier2FRail_N", Vector3(-0.85, 0.0, -6.30), Vector3(7.50, 0.0, -6.30), 1.00)
	_add_balustrade_run(hall, 1, "Atelier2FRail_S", Vector3(-0.85, 0.0, -3.30), Vector3(7.50, 0.0, -3.30), 1.00)
	_add_balustrade_run(hall, 1, "Atelier2FRail_E", Vector3( 7.50, 0.0, -6.30), Vector3(7.50, 0.0, -3.30), 1.00)

	R31Kit.add_floor_rug(hall, _mats, 1, "Atelier2FLabRug", Vector3(-5.60, 4.40, -1.60), Vector2(5.20, 6.00), 0.0, Color(0.22, 0.48, 0.56))
	R31Kit.add_floor_rug(hall, _mats, 1, "Atelier2FGreenRug", Vector3(5.60, 4.40, 2.20), Vector2(4.40, 6.80), 0.0, Color(0.36, 0.62, 0.34))

	# Towering Copper & Brass Alembic Distillation Workbench
	R31Kit.add_counter(hall, _mats, 1, "Atelier2FDistillBench", Vector3(-5.80, 4.40, -3.60), 3.80, 0.96, 0.96, 0.0, "wood_oak_furniture")
	_hall_record_audit(hall, 1, "alchemy_2f_distill_bench", "furniture", Vector3(-5.80, 0.0, -3.60), Vector3(3.94, 0.96, 1.10))

	var brass_col: Color = Color(1.22, 0.98, 0.44)
	var copper_col: Color = Color(1.06, 0.64, 0.40)
	var tow_x: float = -7.00
	var tow_z: float = -3.60
	R31Kit.add_floor_prop_box(hall, _mats, 1, "Alembic2F_Base", Vector3(tow_x, 4.40 + 1.20, tow_z), Vector3(0.60, 0.48, 0.60), "wood_oak_furniture", 1.0, copper_col, 0.0, false)
	R31Kit.add_floor_prop_box(hall, _mats, 1, "Alembic2F_Col", Vector3(tow_x, 4.40 + 1.92, tow_z), Vector3(0.28, 0.96, 0.28), "wood_oak_furniture", 0.8, brass_col, 0.0, false)
	R31Kit.add_floor_prop_box(hall, _mats, 1, "Alembic2F_Bulb", Vector3(tow_x, 4.40 + 2.54, tow_z), Vector3(0.46, 0.36, 0.46), "plaster_sage_trim", 0.8, Color(0.42, 1.05, 0.78), 45.0, false, LAYER_SOLID, 0.65)
	R31Kit.add_floor_prop_box(hall, _mats, 1, "Alembic2F_Condenser", Vector3(tow_x + 0.50, 4.40 + 2.20, tow_z), Vector3(0.72, 0.14, 0.14), "wood_oak_furniture", 0.7, brass_col, 0.0, false)
	R31Kit.add_floor_prop_box(hall, _mats, 1, "Alembic2F_PipeDrop", Vector3(tow_x + 0.80, 4.40 + 1.60, tow_z), Vector3(0.12, 1.06, 0.12), "wood_oak_furniture", 0.6, copper_col, 0.0, false)
	_add_hall_col_box(hall, "Alembic2F_ColBox", Vector3(tow_x + 0.22, 4.40 + 1.75, tow_z), Vector3(1.36, 1.60, 0.68), 0.0, LAYER_SOLID)

	# 3 Glowing Crystal Flasks above bench
	var fg_2f: Node3D = R31Kit._get_floor_parent(hall, 1)
	var crystal_specs: Array = [
		["CrystalFlask2F_Emerald", Vector3(-5.60, 4.40 + 1.24, -3.55), Color(0.36, 1.08, 0.74), "plaster_sage_trim", 0.0],
		["CrystalFlask2F_Gold",    Vector3(-4.90, 4.40 + 1.28, -3.65), Color(1.18, 0.92, 0.34), "plaster_warm_ochre", 1.6],
		["CrystalFlask2F_Teal",    Vector3(-4.20, 4.40 + 1.24, -3.52), Color(0.42, 0.95, 1.12), "rug_teal_cream", 3.1],
	]
	for cs_v: Variant in crystal_specs:
		var csa: Array = cs_v as Array
		var cname: String = str(csa[0])
		var cpos: Vector3 = csa[1] as Vector3
		var ccol: Color = csa[2] as Color
		var ctex: String = str(csa[3])
		var cph: float = float(csa[4])
		var cmi: MeshInstance3D = MeshInstance3D.new()
		cmi.name = cname
		cmi.mesh = _mats._build_uv_box_mesh(Vector3(0.20, 0.30, 0.20), 0.6, 0.6, _mats.get_world_mat(ctex, Vector2.ONE, ccol, false, false, 1.40, ccol))
		cmi.position = cpos
		cmi.rotation_degrees.y = cph * 30.0
		cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fg_2f.add_child(cmi)
		_mats.mark_no_batch(cmi)
		_floating_crystals.append({"node": cmi, "base_y": cpos.y, "phase": cph})

	_add_hall_light(hall, 1, "Atelier2FEmeraldGlow", Vector3(-5.80, 1.85, -3.20), Color("#4BF0B4"), 1.80, 10.5, 0.10, 3.2)

	# Herb Drying Racks strictly mounted to solid walls between 2F windows!
	_add_wall_hanging_herbs(hall, 1, "north", "Atelier2FHerbs_NL", Vector3(-2.90, 1.95, -7.52), 1.30, 0.80, 0.0)
	_add_wall_hanging_herbs(hall, 1, "north", "Atelier2FHerbs_NR", Vector3( 2.90, 1.95, -7.52), 1.30, 0.80, 0.0)
	_add_wall_hanging_herbs(hall, 1, "west",  "Atelier2FHerbs_W",  Vector3(-9.52, 1.95,  0.00), 1.40, 0.80, 90.0)

	# Ancient Alchemy Lectern
	R31Kit.add_floor_prop_box(hall, _mats, 1, "AlchemyLectern_Base", Vector3(-3.80, 4.40 + 0.56, 1.40), Vector3(0.74, 1.12, 0.64), "timber_beam_dark", 1.5, Color.WHITE, 0.0, true, LAYER_SOLID)
	R31Kit.add_floor_prop_box(hall, _mats, 1, "AlchemyLectern_Tome", Vector3(-3.80, 4.40 + 1.15, 1.40), Vector3(0.62, 0.06, 0.44), "bounty_board_parchment", 0.8, Color(1.06, 0.98, 0.86), 0.0, false)
	_hall_record_audit(hall, 1, "alchemy_2f_lectern", "furniture", Vector3(-3.80, 0.0, 1.40), Vector3(0.74, 1.18, 0.64))

	# Sunlit Glass Greenhouse Planters with Lush 3D Indoor Herbs & Flowers (East wing)
	for gp_idx: int in range(2):
		var gz: float = 0.20 if gp_idx == 0 else 4.40
		var gname: String = "GreenhousePlanter_%d" % gp_idx
		R31Kit.add_floor_prop_box(hall, _mats, 1, gname + "_Box", Vector3(6.60, 4.40 + 0.44, gz), Vector3(2.80, 0.88, 1.36), "wood_oak_furniture", 2.0, Color.WHITE, 0.0, true, LAYER_SOLID)
		R31Kit.add_floor_prop_box(hall, _mats, 1, gname + "_Soil", Vector3(6.60, 4.40 + 0.91, gz), Vector3(2.56, 0.06, 1.12), "dirt_path_moss", 1.4, Color(0.56, 0.44, 0.34), 0.0, true, LAYER_SOLID)
		for sx: float in [-1.32, 1.32]:
			for sz: float in [-0.62, 0.62]:
				R31Kit.add_floor_prop_box(hall, _mats, 1, "%s_FramePost_%d_%d" % [gname, int(sx * 10.0), int(sz * 10.0)], Vector3(6.60 + sx, 4.40 + 1.56, gz + sz), Vector3(0.08, 1.36, 0.08), "timber_beam_dark", 1.2, Color.WHITE, 0.0, true, LAYER_SOLID)
		R31Kit.add_floor_prop_box(hall, _mats, 1, gname + "_GlassRoof", Vector3(6.60, 4.40 + 2.26, gz), Vector3(2.74, 0.06, 1.32), "window_warm_leaded", 1.6, Color(0.92, 1.02, 1.06), 0.0, false)
		for hx: float in [-0.85, 0.0, 0.85]:
			R27Props3D.add_3d_potted_plant(fg_2f, _mats, "%s_Herb_%d" % [gname, int(hx * 10.0)], Vector3(6.60 + hx, 4.40 + 0.94, gz), 0.72, float(gp_idx) * 24.0 + hx * 35.0)
			_add_hall_col_cyl(hall, "%s_HerbCol_%d" % [gname, int(hx * 10.0)], Vector3(6.60 + hx, 4.40 + 1.30, gz), 0.28, 0.72, LAYER_SOLID)
		_hall_record_audit(hall, 1, gname.to_lower(), "furniture", Vector3(6.60, 0.0, gz), Vector3(2.80, 2.28, 1.36))

	_add_potted_plant(hall, 1, "Atelier2FPlant_SW", Vector3(-8.40, 0.0, 6.20), 0.88, 22.0)
	_add_potted_plant(hall, 1, "Atelier2FPlant_SE", Vector3( 8.40, 0.0, 6.60), 0.88, -22.0)

	R31Kit.add_floor_wall_sconce(hall, _mats, 1, "south", "Atelier2FSconce_SL", Vector3(-3.00, 4.40 + 2.35, 7.60), 180.0)
	R31Kit.add_floor_wall_sconce(hall, _mats, 1, "south", "Atelier2FSconce_SR", Vector3( 3.00, 4.40 + 2.35, 7.60), 180.0)

	_add_hall_npc(hall, 1, "alchemy_master", "merchant", "首席炼金师 赛琳", Vector3(-5.60, 0.0, -1.50), 0.0, "炼金术大师", "alchemy_synth", "atelier_shop", "alchemy_talk", [
		"这座黄铜与紫铜打造的蒸馏高塔能同时提纯星辉以太与翡翠愈疗圣露！",
		"右手边阳光温室培育着晨风山谷稀有的治愈草本，需要调和高级药剂时随时操作蒸馏台吧。",
	])
	_add_hall_shop(hall, 1, "atelier_shop", "星辉炼金蒸馏台", "星辉炼金蒸馏实验室", "alchemy_synth", "alchemy_synth", "alchemy_master", Vector3(-4.80, 0.0, -0.40), 180.0, "[E] 星辉炼金蒸馏台 · 调和高阶回复圣露")
	_add_hall_interact(hall, 1, "alchemy_2f_alembic", "tavern", "炼金典籍讲台与温室", "[E] 查阅星露炼金药典", Vector3(-3.00, 0.0, 1.40), "泛黄手抄本详细记录着翡翠以太与月光草的蒸馏火候，玻璃温室里的草药散发着清雅香气。")


# ---------------------------------------------------------------------------
# 4. mia_bakery — 米娅蜂蜜面包坊与茶室 (1F / 2F, 18 x 15m)
# ---------------------------------------------------------------------------
func _build_mia_bakery(cmap: Dictionary) -> void:
	var ext_windows: Array[Dictionary] = [
		{"wall": "front", "offset": -5.0, "y": 1.95, "w": 2.15, "h": 1.65},
		{"wall": "front", "offset":  5.0, "y": 1.95, "w": 2.15, "h": 1.65},
		{"wall": "front", "offset": -4.8, "y": 4.95, "w": 1.85, "h": 1.35},
		{"wall": "front", "offset":  0.0, "y": 4.95, "w": 1.85, "h": 1.35},
		{"wall": "front", "offset":  4.8, "y": 4.95, "w": 1.85, "h": 1.35},
		{"wall": "back",  "offset": -4.5, "y": 1.95, "w": 1.75, "h": 1.55},
		{"wall": "back",  "offset":  4.5, "y": 1.95, "w": 1.75, "h": 1.55},
		{"wall": "back",  "offset": -4.5, "y": 4.95, "w": 1.75, "h": 1.35},
		{"wall": "back",  "offset":  4.5, "y": 4.95, "w": 1.75, "h": 1.35},
		{"wall": "left",  "offset":  2.2, "y": 1.95, "w": 1.85, "h": 1.55},
		{"wall": "right", "offset":  2.2, "y": 1.95, "w": 1.85, "h": 1.55},
		{"wall": "left",  "offset":  0.0, "y": 4.95, "w": 1.85, "h": 1.35},
		{"wall": "right", "offset":  0.0, "y": 4.95, "w": 1.85, "h": 1.35},
	]
	var int_windows: Array[Dictionary] = [
		{"wall": "south", "offset": -5.2, "y": 2.00, "w": 2.05, "h": 1.65, "floor_idx": 0},
		{"wall": "south", "offset":  5.2, "y": 2.00, "w": 2.05, "h": 1.65, "floor_idx": 0},
		{"wall": "north", "offset":  0.6, "y": 2.00, "w": 1.75, "h": 1.60, "floor_idx": 0},
		{"wall": "west",  "offset":  2.6, "y": 2.00, "w": 1.85, "h": 1.60, "floor_idx": 0},
		{"wall": "east",  "offset":  2.6, "y": 2.00, "w": 1.85, "h": 1.60, "floor_idx": 0},
		{"wall": "north", "offset": -5.0, "y": 6.00, "w": 1.95, "h": 1.75, "floor_idx": 1},
		{"wall": "north", "offset":  0.0, "y": 6.00, "w": 1.95, "h": 1.75, "floor_idx": 1},
		{"wall": "north", "offset":  5.0, "y": 6.00, "w": 1.95, "h": 1.75, "floor_idx": 1},
		{"wall": "south", "offset": -5.0, "y": 6.00, "w": 1.95, "h": 1.75, "floor_idx": 1},
		{"wall": "south", "offset":  0.0, "y": 6.00, "w": 1.95, "h": 1.75, "floor_idx": 1},
		{"wall": "south", "offset":  5.0, "y": 6.00, "w": 1.95, "h": 1.75, "floor_idx": 1},
		{"wall": "west",  "offset": -3.2, "y": 6.00, "w": 2.05, "h": 1.75, "floor_idx": 1},
		{"wall": "west",  "offset":  3.2, "y": 6.00, "w": 2.05, "h": 1.75, "floor_idx": 1},
		{"wall": "east",  "offset": -3.2, "y": 6.00, "w": 2.05, "h": 1.75, "floor_idx": 1},
		{"wall": "east",  "offset":  3.2, "y": 6.00, "w": 2.05, "h": 1.75, "floor_idx": 1},
	]
	var ext_cfg: Dictionary = _merge_contract_cfg(cmap, "mia_bakery", {
		"id": "mia_bakery",
		"name_zh": "米娅蜂蜜面包坊与茶室",
		"center": Vector3(12.0, 9.0, 77.0),
		"face_target_xz": Vector2(10.0, 52.0),
		"ext_size": Vector3(18.0, 6.6, 14.0),
		"floors_count": 2,
		"floor_2f_y": 3.4,
		"wall_tex": "plaster_warm_ochre",
		"plinth_tex": "stone_foundation",
		"roof_tex": "roof_slate_blue",
		"window_tex": "window_warm_leaded",
		"door_style": "cottage",
		"door_width": 2.6,
		"door_height": 2.8,
		"sign_kind": "bakery",
		"has_chimney": true,
		"chimney_local_xz": Vector2(-4.8, -5.2),
		"has_dormers": true,
		"windows": ext_windows,
	})
	var int_cfg: Dictionary = _merge_contract_cfg(cmap, "mia_bakery", {
		"id": "mia_bakery",
		"name_zh": "米娅蜂蜜面包坊与茶室",
		"pocket_origin": Vector3(360.0, -120.0, 0.0),
		"int_size": Vector3(18.0, 8.4, 15.0),
		"floors": [
			{"idx": 0, "code": "1F", "label_zh": "1F 蜂蜜烘焙烤炉坊", "y_local": 0.0, "ceil_h": 4.2},
			{"idx": 1, "code": "2F", "label_zh": "2F 阳光观景下午茶室", "y_local": 4.2, "ceil_h": 4.0},
		],
		"wall_tex": "plaster_warm_ochre",
		"plinth_tex": "stone_foundation",
		"floor_tex": "wood_planks_oak",
		"floor_2f_tex": "wood_planks_oak",
		"roof_rafter_tex": "timber_beam_dark",
		"window_tex": "window_warm_leaded",
		"door_style": "cottage",
		"door_width": 2.6,
		"door_height": 2.8,
		"windows": int_windows,
		"stair_openings": [
			{"floor_idx": 1, "rect_xz": Rect2(-1.65, -5.95, 7.90, 2.70)},
		],
	})
	var hall: Dictionary = _register_ext_and_hall(ext_cfg, int_cfg)

	R31Kit.add_interior_staircase(hall, _mats, "BakeryOakStair", 0, 1, Vector3(6.00, 0.0, -4.60), Vector3(-1.40, 4.20, -4.60), 2.20, 14, "wood_oak_furniture", "timber_beam_dark")
	R31Kit.add_ceiling_chandelier(hall, _mats, "BakeryChandelierW", Vector3(-4.20, 8.20, 0.80), 1.55, 1.15, 2.2, 14.0)
	R31Kit.add_ceiling_chandelier(hall, _mats, "BakeryChandelierE", Vector3( 4.20, 8.20, 0.80), 1.55, 1.15, 2.2, 14.0)

	# -----------------------------------------------------------------------
	# Floor 1F: 蜂蜜烘焙烤炉坊 (y = 0.0m)
	# -----------------------------------------------------------------------
	var fg_1f: Node3D = R31Kit._get_floor_parent(hall, 0)
	R31Kit.add_floor_rug(hall, _mats, 0, "Bakery1FRug", Vector3(-5.15, 0.0, 1.90), Vector2(2.60, 3.20), 0.0, Color(0.86, 0.62, 0.28))

	# Red-brick Dome Hearth Oven (stopping cleanly at 3.88m below 2F slab bottom 3.96!)
	var ov_omni: OmniLight3D = R31Kit.add_hearth_fireplace(hall, _mats, 0, "BakeryBrickOven", Vector3(-4.80, 0.0, -5.40), 0.0, 0.96, 3.88)
	if ov_omni != null:
		ov_omni.omni_range = 11.5
	var ov_flame: Node3D = fg_1f.get_node_or_null("BakeryBrickOven/HearthFire3D/FlamePlumes3D") as Node3D
	if ov_flame != null:
		_flame_plumes.append({"node": ov_flame, "phase": 1.3})
	R31Kit.add_floor_prop_box(hall, _mats, 0, "BakeryOvenDomeCrown", Vector3(-4.80, 2.54, -5.02), Vector3(1.96, 0.50, 0.92), "hearth_brick_stone", 2.2, Color.WHITE, 0.0, true, LAYER_SOLID)
	_hall_record_audit(hall, 0, "bakery_1f_brick_oven", "furniture", Vector3(-4.80, 0.0, -5.40), Vector3(2.12, 2.50, 1.50))

	# Kneading Workbench + Flour Sacks + Wheat Sheaf
	R31Kit.add_oak_table_set(hall, _mats, 0, "BakeryKneadingBench", Vector3(-6.00, 0.0, -1.80), Vector2(2.40, 1.00), 0.0, false, false)
	R31Kit.add_floor_prop_box(hall, _mats, 0, "BakeryDoughLoafA", Vector3(-6.45, 0.86, -1.80), Vector3(0.36, 0.12, 0.28), "plaster_warm_ochre", 0.8, Color(1.08, 0.92, 0.62), 10.0, false)
	R31Kit.add_floor_prop_box(hall, _mats, 0, "BakeryDoughLoafB", Vector3(-5.55, 0.86, -1.80), Vector3(0.34, 0.12, 0.26), "plaster_warm_ochre", 0.8, Color(1.10, 0.88, 0.56), -14.0, false)
	_hall_record_audit(hall, 0, "bakery_1f_kneading_bench", "furniture", Vector3(-6.00, 0.0, -1.80), Vector3(2.40, 0.80, 1.00))

	R31Kit.add_floor_prop_box(hall, _mats, 0, "BakeryFlourSackA", Vector3(-7.40, 0.34, -5.10), Vector3(0.62, 0.68, 0.58), "sail_cloth_cream", 1.5, Color(0.98, 0.94, 0.84), 12.0, true, LAYER_SOLID)
	R31Kit.add_floor_prop_box(hall, _mats, 0, "BakeryFlourSackB", Vector3(-6.68, 0.30, -5.20), Vector3(0.56, 0.60, 0.54), "sail_cloth_cream", 1.5, Color(0.95, 0.90, 0.78), -18.0, true, LAYER_SOLID)
	R27Props3D.add_3d_wheat_sheaf(fg_1f, _mats, "BakeryWheatSheaf_W", Vector3(-7.50, 0.0, -3.70), 0.94, 15.0)
	_add_hall_col_cyl(hall, "BakeryWheatSheaf_W_Col", Vector3(-7.50, 0.56, -3.70), 0.38, 1.12, LAYER_SOLID)

	# Oak Pastry Display Counter (West-Center) + Bread Rack (East-South)
	R31Kit.add_counter(hall, _mats, 0, "BakeryPastryCounter", Vector3(-3.20, 0.0, 2.00), 3.40, 0.88, 1.02, 90.0, "wood_oak_furniture")
	R31Kit.add_floor_prop_box(hall, _mats, 0, "BakeryCounterPost", Vector3(-3.20, 0.55, 4.18), Vector3(0.92, 1.10, 0.92), "timber_beam_dark", 1.8, Color.WHITE, 0.0, true, LAYER_SOLID)
	R31Kit.add_counter(hall, _mats, 0, "BakeryPastryReturn", Vector3(-4.65, 0.0, 4.18), 1.90, 0.86, 1.02, 0.0, "wood_oak_furniture")
	R27Props3D.add_3d_food_feast(fg_1f, _mats, "BakeryLoavesFeastA", Vector3(-3.20, 1.02, 1.15), 0.86, 90.0)
	R27Props3D.add_3d_food_feast(fg_1f, _mats, "BakeryLoavesFeastB", Vector3(-3.20, 1.02, 2.85), 0.86, 90.0)
	R31Kit.add_floor_prop_box(hall, _mats, 0, "BakeryHoneyCakeTray", Vector3(-4.55, 1.08, 4.18), Vector3(0.42, 0.12, 0.38), "plaster_warm_ochre", 1.0, Color(1.14, 0.84, 0.36), 8.0, false)
	R27Props3D.add_3d_lantern(fg_1f, _mats, "BakeryCounterLamp", Vector3(-3.20, 1.02, 2.00), 0.30, 0.38, 1.50, false)
	_hall_record_audit(hall, 0, "bakery_1f_pastry_counter", "furniture", Vector3(-3.20, 0.0, 2.00), Vector3(1.02, 1.02, 3.54))

	R31Kit.add_bookshelf(hall, _mats, 0, "Bakery1FSideRackE", Vector3(7.90, 0.0, 0.20), 2.10, 2.30, -90.0)
	R31Kit.add_crate_stack(hall, _mats, 0, "Bakery1FFruitCratesSE", Vector3(7.20, 0.0, 5.40), -18.0, "market_fruit_crates", Color.WHITE)
	_add_potted_plant(hall, 0, "Bakery1FPlant_SE", Vector3(7.80, 0.0, 6.40), 0.82, -22.0)

	_add_wall_hanging_herbs(hall, 0, "north", "Bakery1FHerbs_N", Vector3(-1.40, 2.55, -7.02), 1.25, 0.78, 0.0)
	R31Kit.add_floor_wall_sconce(hall, _mats, 0, "south", "Bakery1FSconce_SL", Vector3(-2.60, 2.50, 7.10), 180.0)
	R31Kit.add_floor_wall_sconce(hall, _mats, 0, "south", "Bakery1FSconce_SR", Vector3( 2.60, 2.50, 7.10), 180.0)

	# Mia NPC with ALL 4 LOCKED ORIGINAL CHINESE LINES [1,0,2,3] verbatim + mia_bakery shop
	_add_hall_npc(hall, 0, "mia", "mia", "面包坊主 米娅", Vector3(-4.60, 0.0, 2.00), 90.0, "晨风面包坊店主", "bakery_shop", "mia_bakery", "mia_locked", LOCKED_MIA_LINES)
	_add_hall_shop(hall, 0, "mia_bakery", "米娅蜂蜜面包坊", "米娅蜂蜜面包坊与茶室", "item_shop", "bakery", "mia", Vector3(-1.80, 0.0, 2.00), -90.0, "[E] 米娅蜂蜜面包坊 · 蜂蜜面包与补给")

	# -----------------------------------------------------------------------
	# Floor 2F: 阳光观景下午茶室 (y = +4.2m)
	# -----------------------------------------------------------------------
	# Guardrail around stair opening Rect2(-1.65, -5.95, 7.90, 2.70) — West (x = -1.65) open!
	_add_balustrade_run(hall, 1, "Bakery2FRail_N", Vector3(-1.65, 0.0, -6.00), Vector3(6.30, 0.0, -6.00), 1.00)
	_add_balustrade_run(hall, 1, "Bakery2FRail_S", Vector3(-1.65, 0.0, -3.20), Vector3(6.30, 0.0, -3.20), 1.00)
	_add_balustrade_run(hall, 1, "Bakery2FRail_E", Vector3( 6.30, 0.0, -6.00), Vector3(6.30, 0.0, -3.20), 1.00)

	R31Kit.add_floor_rug(hall, _mats, 1, "TeaSalon2FRugW", Vector3(-5.00, 4.20, 2.00), Vector2(4.60, 6.80), 0.0, Color(0.88, 0.66, 0.34))
	R31Kit.add_floor_rug(hall, _mats, 1, "TeaSalon2FRugE", Vector3( 4.40, 4.20, 2.00), Vector2(4.60, 6.80), 0.0, Color(0.88, 0.66, 0.34))

	# 4 Lace-Draped Café Tables with Tiered Pastry Stands
	_add_tea_cafe_table(hall, 1, "TeaTable2F_NW", Vector3(-5.40, 0.0, 0.10), 0)
	_add_tea_cafe_table(hall, 1, "TeaTable2F_SW", Vector3(-5.40, 0.0, 4.10), 1)
	_add_tea_cafe_table(hall, 1, "TeaTable2F_NE", Vector3( 4.40, 0.0, 0.10), 2)
	_add_tea_cafe_table(hall, 1, "TeaTable2F_SE", Vector3( 4.40, 0.0, 4.10), 3)

	# Pastry & Tea Sideboard along West solid pier (between z = -3.2 and +3.2 windows!)
	R31Kit.add_counter(hall, _mats, 1, "TeaSalonSideboardW", Vector3(-8.05, 4.20, 0.0), 2.30, 0.72, 0.94, 90.0, "wood_oak_furniture")
	R27Props3D.add_3d_food_feast(R31Kit._get_floor_parent(hall, 1), _mats, "TeaSalonSideboardFeast", Vector3(-8.05, 4.20 + 0.94, 0.0), 0.80, 90.0)
	_add_hall_col_box(hall, "TeaSalonSideboardFeast_Col", Vector3(-8.05, 4.20 + 0.98, 0.0), Vector3(0.86, 0.16, 2.44), 0.0, LAYER_SOLID)
	_hall_record_audit(hall, 1, "bakery_2f_sideboard", "furniture", Vector3(-8.05, 0.0, 0.0), Vector3(0.86, 0.94, 2.44))

	# Indoor Flowering Potted Planters framing sunlit bay windows
	_add_potted_plant(hall, 1, "TeaSalonPlant_NW", Vector3(-7.90, 0.0, -5.80), 0.86, 18.0)
	_add_potted_plant(hall, 1, "TeaSalonPlant_SW", Vector3(-7.90, 0.0,  6.20), 0.86, 35.0)
	_add_potted_plant(hall, 1, "TeaSalonPlant_SE", Vector3( 7.90, 0.0,  6.20), 0.86, -35.0)
	_add_potted_plant(hall, 1, "TeaSalonPlant_NE", Vector3( 7.90, 0.0, -1.20), 0.84, -18.0)

	# Window Flower Boxes on solid floor beneath South & East bay windows
	for fb_spec: Array in [
		["TeaWindowFlower_SL", Vector3(-5.00, 4.20 + 0.24,  6.85), 0.0],
		["TeaWindowFlower_SR", Vector3( 5.00, 4.20 + 0.24,  6.85), 0.0],
		["TeaWindowFlower_E",  Vector3( 8.32, 4.20 + 0.24,  3.20), -90.0],
	]:
		var fbn: String = str(fb_spec[0])
		var fbp: Vector3 = fb_spec[1] as Vector3
		var fby: float = float(fb_spec[2])
		R31Kit.add_floor_prop_box(hall, _mats, 1, fbn + "_Box", fbp, Vector3(1.50, 0.48, 0.46), "wood_oak_furniture", 1.2, Color.WHITE, fby, true, LAYER_SOLID)
		R31Kit.add_floor_prop_box(hall, _mats, 1, fbn + "_BloomA", fbp + Vector3(0.0, 0.30, 0.0), Vector3(1.30, 0.14, 0.30), "grass_terrace_wheat", 0.8, Color(0.56, 0.86, 0.42), fby, false)
		R31Kit.add_floor_prop_box(hall, _mats, 1, fbn + "_BloomB", fbp + Vector3(0.0, 0.40, 0.0), Vector3(0.95, 0.10, 0.22), "awning_red_cream", 0.6, Color(1.12, 0.78, 0.44), fby, false)

	R31Kit.add_floor_wall_sconce(hall, _mats, 1, "south", "Bakery2FSconce_SL", Vector3(-2.50, 4.20 + 2.30, 7.10), 180.0)
	R31Kit.add_floor_wall_sconce(hall, _mats, 1, "south", "Bakery2FSconce_SR", Vector3( 2.50, 4.20 + 2.30, 7.10), 180.0)

	# 2 Tea-Time Patron NPCs on 2F
	_add_hall_npc(hall, 1, "bakery_tea_patron_1", "villager_f", "茶室常客 索菲", Vector3(-3.80, 0.0, 4.10), 90.0, "下午茶客", "", "", "", [
		"二楼观景茶室的蕾丝茶桌沐浴在午后阳光里，配上三层点心架上的蜂蜜酥塔真是绝妙！",
		"从花窗望出去，还能想象楼下米娅正忙着把刚出炉的面包摆上柜台呢。",
	])
	_add_hall_npc(hall, 1, "bakery_tea_patron_2", "patron_b", "老学士 温斯顿", Vector3(2.80, 0.0, 4.10), -90.0, "茶客", "", "", "", [
		"我每天下午都会来二楼点一壶晨风红茶配蜂蜜松饼，安静得连翻书声都听得清清楚楚。",
	])
	_add_hall_interact(hall, 1, "bakery_2f_tea_table", "tavern", "阳光观景三层点心茶桌", "[E] 察看蕾丝花边下午茶点心架", Vector3(2.80, 0.0, 0.10), "精巧双层瓷盘上码着金黄蜂蜜玛德琳与草莓果酱酥塔，茶壶还冒着微温的热气。")
