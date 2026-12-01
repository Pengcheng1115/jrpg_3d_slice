extends Node
class_name R26InteractionManager

## Round 26 Full 4-Tier HD-2D Town Interaction Manager.
## - Spawns 24+ HD-2D pixel NPC sprites across all 4 tiers (0m Harbor -> +12m Cliff
##   -> +24m/26.4m Market/Plaza/Grand Tavern/Guild Hall -> +34m Chapel -> +46m Windmill)
##   plus 6 animated pixel pigeons on Fountain Plaza.
## - Enforces locked Morris ([1,0,2,1]) & Mia ([1,0,2,3]) 8 original Chinese lines verbatim.
## - Integrates TownShopUI for Hawk's Forge (weapon_shop), Apothecary (item_shop),
##   Harbor Trade Market (harbor_market -> item_shop), Guild Bounties, Bag/Equip ([B]),
##   Marta's 30G Inn Rest, and Style A Mechanical Elevator Floor Selector (0m / +12m / +24m).

const TownShopUIScript := preload("res://scripts/voxel_r11/town_shop_ui.gd")

const LAYER_WALKABLE := 1
const LAYER_SOLID := 2
const LAYER_NPC := 4
const CHAR_HEIGHT_M := 1.62

# Locked Original Redline Dialogue: Morris [1, 0, 2, 1] & Mia [1, 0, 2, 3]
const LOCKED_MORRIS_SPEAKER := "镇长 莫里斯"
const LOCKED_MORRIS_EXPRS: Array[int] = [1, 0, 2, 1]
const LOCKED_MORRIS_LINES: Array[String] = [
	"欢迎回到晨风镇，艾伦！最近北门外聚集了不少魔物，镇里的商队都暂时停下来了。",
	"你看广场周围——西南边是老酒馆，东北石阶高台上的镇长官邸与风车磨坊今天也在迎风运转呢。",
	"你的同伴莉娜和巴隆已经在北门外先一步侦察了，出发前可以去东南角的面包杂货铺找米娅问问补给。",
	"沿着中央喷泉往北直走穿过石城门就能迎战魔物，祝你们凯旋！",
]

const LOCKED_MIA_SPEAKER := "面包坊主 米娅"
const LOCKED_MIA_EXPRS: Array[int] = [1, 0, 2, 3]
const LOCKED_MIA_LINES: Array[String] = [
	"早安，艾伦！刚出炉的蜂蜜面包香气飘满整条街呢，你准备出北门巡逻吗？",
	"我往你的行囊里放好了 4 份治疗草药和 3 瓶魔力以太，战斗中按【道具】就能立刻使用哦。",
	"还有个小诀窍：战斗中全队共享一条【极限槽】，攻击和受伤都会攒满它，100% 时能发动金色合击必杀！",
	"巴隆会用重盾守住前排，莉娜的星辉愈疗能同时治疗全队，快去北门外和他们汇合吧！",
]

const RICH_CHAR_DIALOGUES := {
	"owen": [
		"早安，艾伦！潮水正稳，三条白帆货船清晨刚在 0m 河港商业码头系紧缆绳。",
		"西边的水车磨坊十六片橡木叶轮今天转得格外有劲，把新收的麦子磨成粉送往米娅的面包坊；乘东侧机械升降梯就能一路直上 +24m 主城！",
	],
	"guard_rain": [
		"站稳了，旅人！这里是 +12m 崖壁中城西门哨卡，脚下就是横跨西峡谷激流的七孔石桥。",
		"桥北崖壁上那些悬挑木屋和瀑布观景栈道都已经加固完毕，沿着中央大石阶往上就能直达南门拱廊集市。",
	],
	"clara": [
		"愿晨风与圣光轻拂你的肩头，艾伦。站在 +34m 晨风圣堂高台，可以望见整座四层山城与南方的河港白帆。",
		"圣堂彩绘玻璃在夕阳里最是温暖，若冒险途中感到疲惫，随时欢迎回来歇一歇。",
	],
	"harold": [
		"哈哈，终于爬到 +46m 巨风车峰顶观景台啦！这里的海风和谷风交汇，推动着二十多米高的风车巨翼日夜转动。",
		"往南俯瞰，圣堂、大酒馆、拱廊商街、七孔长桥和 0m 河港尽收眼底——这就是我们的晨风镇！",
	],
	"guild_clerk": [
		"欢迎来到晨风冒险者行会！桌上的海港峡谷沙盘标出了最近四层城区的探索委托与商路动向。",
		"调查墙边的委托公告板就能接取或交付赏金，二楼风铃大酒馆和锻造铺的补给也随时准备着。",
	],
}

const FLAVOR_DIALOGUES := {
	"hawk_forge_talk": "炉火正旺！风钢骑士剑和风铃骑士胸甲刚淬完火，快挑件趁手的兵刃吧。",
	"fruit_stall_talk": "今早刚从西坡果园摘下的蜜苹果和晨风鲜花，甜香扑鼻，带几份路上补给再好不过了！",
	"alchemy_talk": "翡翠以太露和星辉药草刚刚调和完毕，冒险出门可别忘了带足回复药水。",
	"harbor_market_talk": "海盐鱼干、航海帆布和远洋补给药草刚卸船，快来看看河港特产！",
	"craft_talk": "这些手工风铃和织锦挂毯可是晨风镇的招牌，挂在行囊边还能迎风作响呢。",
	"town_chatter_market": "南门这条拱廊集市改建成遮阳木廊后，就算正午逛街也凉快又亮堂！",
	"town_chatter_cafe": "坐在面包坊和货车旁喝杯热麦茶，能听见整个集市的叫卖声和风铃叮当。",
	"town_chatter_canyon": "顺着西侧石栏望出去，七孔古桥、麦田梯田和巨风车一览无遗，黄昏的峡谷真美。",
	"town_chatter_bridge": "站在 +28.8m 的风铃天桥上俯瞰南门商街，整条拱廊和喷泉广场热闹极了！",
}

const VALID_CHAR_KEYS := [
	"aren", "lina", "mia", "morris", "marta", "hawk", "merchant",
	"bard", "villager_f", "patron_a", "patron_b", "owen", "clara",
	"guard_rain", "harold",
]

var spawned_npcs: Array[Dictionary] = []
var spawned_pigeons: Array[Dictionary] = []
var shop_anchors: Array[Dictionary] = []
var extra_anchors: Array[Dictionary] = []
var elevator_call_anchors: Array[Dictionary] = []
var shop_ui: TownShopUI = null
var ui_hud: R26UIStyleAHUD = null

var _actors_root: Node3D = null
var _mats: Object = null
var _player_ctrl: R26PlayerController = null
var _cliff_builder: Node = null
var _active_prompt: Dictionary = {}
var _highlighted_actor: R25HD2DSpriteActor = null

var _seq_active: bool = false
var _seq_speaker: String = ""
var _seq_portrait_id: String = ""
var _seq_lines: Array[String] = []
var _seq_exprs: Array[int] = []
var _seq_idx: int = 0
var _seq_opened_frame: int = -1
var _last_dialogue_record: Dictionary = {}
var _last_inn_result: Dictionary = {}
var _mia_greeted_once: bool = false


func setup(
	actors_root: Node3D,
	mats: Object,
	player_ctrl: R26PlayerController,
	builders: Dictionary,
	hud: R26UIStyleAHUD
) -> void:
	_actors_root = actors_root
	_mats = mats
	_player_ctrl = player_ctrl
	_cliff_builder = builders.get("tier1", null) as Node
	ui_hud = hud
	_clear_existing()

	_setup_shop_ui()
	if _player_ctrl != null:
		if not _player_ctrl.is_connected("interact_pressed", Callable(self, "_on_interact_pressed")):
			_player_ctrl.connect("interact_pressed", Callable(self, "_on_interact_pressed"))
		if not _player_ctrl.is_connected("bag_pressed", Callable(self, "_on_bag_pressed")):
			_player_ctrl.connect("bag_pressed", Callable(self, "_on_bag_pressed"))

	if ui_hud != null:
		ui_hud.handle_hotkeys_internally = false
		if not ui_hud.is_connected("dialogue_advance_requested", Callable(self, "advance_dialogue")):
			ui_hud.connect("dialogue_advance_requested", Callable(self, "advance_dialogue"))
		if not ui_hud.is_connected("bag_requested", Callable(self, "_on_bag_pressed")):
			ui_hud.connect("bag_requested", Callable(self, "_on_bag_pressed"))
		if not ui_hud.is_connected("elevator_floor_selected", Callable(self, "_on_elevator_floor_selected")):
			ui_hud.connect("elevator_floor_selected", Callable(self, "_on_elevator_floor_selected"))

	var npc_specs: Array[Dictionary] = []
	var seen_npc_ids: Dictionary = {}
	for bkey in ["tier0", "tier1", "tier2", "tavern", "tier3"]:
		var b := builders.get(bkey, null) as Node
		if b == null:
			continue
		if b.has_method("get_npc_anchors"):
			for v in (b.call("get_npc_anchors") as Array):
				if v is Dictionary:
					var d := v as Dictionary
					var nid := str(d.get("id", ""))
					if nid.is_empty() or not seen_npc_ids.has(nid):
						if not nid.is_empty():
							seen_npc_ids[nid] = true
						npc_specs.append(d)
		if b.has_method("get_shop_anchors"):
			for sv in (b.call("get_shop_anchors") as Array):
				if sv is Dictionary:
					shop_anchors.append(_normalize_anchor(sv as Dictionary, "shop"))
		if b.has_method("get_interact_anchors"):
			for iv in (b.call("get_interact_anchors") as Array):
				if iv is Dictionary:
					extra_anchors.append(_normalize_anchor(iv as Dictionary, "tavern"))

	_ensure_minimum_24_npcs(npc_specs, seen_npc_ids)
	_spawn_all_npcs(npc_specs)

	if _cliff_builder != null and _cliff_builder.has_method("get_elevator_call_anchors"):
		for ev in (_cliff_builder.call("get_elevator_call_anchors") as Array):
			if ev is Dictionary:
				elevator_call_anchors.append(_normalize_anchor(ev as Dictionary, "elev_call"))
	if elevator_call_anchors.is_empty():
		elevator_call_anchors = [
			{"id": "elev_call_0", "kind": "elev_call", "stop_idx": 0, "pos": Vector3(20.0, 0.0, 48.0), "label": "[E] 机械升降梯 · 选择楼层 (0m / +12m / +24m)", "radius": 2.8},
			{"id": "elev_call_1", "kind": "elev_call", "stop_idx": 1, "pos": Vector3(19.2, 12.0, 45.2), "label": "[E] 机械升降梯 · 选择楼层 (0m / +12m / +24m)", "radius": 2.8},
			{"id": "elev_call_2", "kind": "elev_call", "stop_idx": 2, "pos": Vector3(19.2, 24.0, 45.2), "label": "[E] 机械升降梯 · 选择楼层 (0m / +12m / +24m)", "radius": 2.8},
		]

	var pigeon_pts: Array[Vector3] = []
	var t2 := builders.get("tier2", null) as Node
	if t2 != null and t2.has_method("get_pigeon_anchors"):
		for pv in (t2.call("get_pigeon_anchors") as Array):
			if pv is Vector3:
				pigeon_pts.append(pv as Vector3)
	if pigeon_pts.is_empty():
		pigeon_pts = [
			Vector3(-2.6, 26.4, -12.4), Vector3(-3.6, 26.4, -11.2), Vector3(3.8, 26.4, -11.4),
			Vector3(3.3, 26.4, -15.8), Vector3(-3.4, 26.4, -16.6), Vector3(1.8, 26.4, -18.2),
		]
	_spawn_pigeons(pigeon_pts)

	if ui_hud != null:
		ui_hud.set_active_town_refs(_player_ctrl, self, _cliff_builder, shop_ui)
		ui_hud.sync_r26_markers(shop_anchors, spawned_npcs)


func _ensure_minimum_24_npcs(npc_specs: Array[Dictionary], seen_ids: Dictionary) -> void:
	var backups := [
		{"id": "harbor_dockhand_a", "char_key": "patron_a", "name": "港口搬运工", "pos": Vector3(-8.5, 0.0, 62.0), "yaw_deg": 20.0, "tier": "0m", "line": "刚从货船卸下橡木桶和海盐香料，准备装车送上升降梯。"},
		{"id": "harbor_fisher_b", "char_key": "villager_f", "name": "码头渔娘", "pos": Vector3(7.0, 0.0, 68.5), "yaw_deg": 180.0, "tier": "0m", "line": "清晨出海捕来的银鳞鱼还在木桶里活蹦乱跳呢！"},
		{"id": "cliff_tea_patron", "char_key": "patron_b", "name": "崖壁旅人", "pos": Vector3(-14.0, 12.0, 39.0), "yaw_deg": 165.0, "tier": "+12m", "line": "站在 +12m 悬崖栈道喝着热茶看下方帆船进港，别提多惬意了。"},
		{"id": "chapel_pilgrim_a", "char_key": "villager_f", "name": "圣堂巡礼者", "pos": Vector3(9.5, 34.0, -54.0), "yaw_deg": 75.0, "tier": "+34m", "line": "清晨顺着东北长阶走上来祈福，风铃声一直伴随到圣堂门前。"},
		{"id": "summit_observer_b", "char_key": "patron_a", "name": "峰顶旅人", "pos": Vector3(6.8, 46.0, -76.0), "yaw_deg": -20.0, "tier": "+46m", "line": "从这儿往下望，整个四层晨风镇的屋顶与峡谷麦田就像画卷一样！"},
	]
	for b in backups:
		if npc_specs.size() >= 24:
			break
		var bid := str(b["id"])
		if not seen_ids.has(bid):
			seen_ids[bid] = true
			npc_specs.append(b)


func _normalize_anchor(raw: Dictionary, default_kind: String) -> Dictionary:
	var d := raw.duplicate(true)
	if not d.has("pos"):
		if d.has("world_pos") and d["world_pos"] is Vector3:
			d["pos"] = d["world_pos"]
		elif d.has("x") and d.has("z"):
			d["pos"] = Vector3(float(d.get("x", 0.0)), float(d.get("y", 0.0)), float(d.get("z", 0.0)))
		else:
			d["pos"] = Vector3.ZERO
	elif d["pos"] is Array and (d["pos"] as Array).size() >= 3:
		var pa := d["pos"] as Array
		d["pos"] = Vector3(float(pa[0]), float(pa[1]), float(pa[2]))
	if not d.has("kind"):
		d["kind"] = default_kind
	if not d.has("label"):
		d["label"] = str(d.get("prompt", d.get("title", "[E] 互动")))
	if not d.has("name"):
		d["name"] = str(d.get("title", d.get("name_zh", d.get("id", "商铺"))))
	if not d.has("service"):
		var st := str(d.get("shop_type", ""))
		if st == "weapon":
			d["service"] = "weapon_shop"
		elif st == "item" or st == "harbor":
			d["service"] = "item_shop"
		elif st == "inn":
			d["service"] = "inn_rest"
		elif st == "guild":
			d["service"] = "guild_bounties"
		else:
			d["service"] = st
	return d


func _clear_existing() -> void:
	for nd in spawned_npcs:
		var b := nd.get("body", null) as Node
		if is_instance_valid(b):
			b.queue_free()
	spawned_npcs.clear()
	for pd in spawned_pigeons:
		var n := pd.get("node", null) as Node
		if is_instance_valid(n):
			n.queue_free()
	spawned_pigeons.clear()
	shop_anchors.clear()
	extra_anchors.clear()
	elevator_call_anchors.clear()
	_active_prompt.clear()
	_highlighted_actor = null
	_mia_greeted_once = false
	if is_instance_valid(shop_ui):
		shop_ui.queue_free()
	shop_ui = null


func _setup_shop_ui() -> void:
	shop_ui = TownShopUIScript.new()
	shop_ui.name = "R26TownShopUI"
	_actors_root.add_child(shop_ui)
	shop_ui.set_hud_visible(false)
	shop_ui.set("_shortcuts_enabled", false)


func _resolve_char_key(raw_key: String, nid: String) -> String:
	var cands: Array[String] = [raw_key, nid]
	for c in cands:
		var cl: String = c.strip_edges().to_lower()
		if cl in VALID_CHAR_KEYS:
			return cl
	if "owen" in nid:
		return "owen"
	if "clara" in nid:
		return "clara"
	if "rain" in nid:
		return "guard_rain"
	if "harold" in nid:
		return "harold"
	if "morris" in nid:
		return "morris"
	if "mia" in nid:
		return "mia"
	if "marta" in nid:
		return "marta"
	if "hawk" in nid:
		return "hawk"
	if "bard" in nid:
		return "bard"
	if "guild" in nid or "clerk" in nid:
		return "villager_f"
	if "merchant" in nid or "alchemy" in nid or "craft" in nid or "harbor_market" in nid:
		return "merchant"
	if "patron_b" in nid:
		return "patron_b"
	if "patron" in nid:
		return "patron_a"
	return "villager_f"


func _spawn_all_npcs(specs: Array[Dictionary]) -> void:
	for sp in specs:
		var nid := str(sp.get("id", "npc_%d" % spawned_npcs.size()))
		var nname := str(sp.get("name_zh", sp.get("name", nid)))
		var char_key := _resolve_char_key(str(sp.get("char_key", sp.get("sprite_key", ""))), nid)
		var pos := Vector3.ZERO
		if sp.has("pos") and sp["pos"] is Vector3:
			pos = sp["pos"] as Vector3
		elif sp.has("pos") and sp["pos"] is Array and (sp["pos"] as Array).size() >= 3:
			var pa := sp["pos"] as Array
			pos = Vector3(float(pa[0]), float(pa[1]), float(pa[2]))
		else:
			pos = Vector3(float(sp.get("x", 0.0)), float(sp.get("y", 0.0)), float(sp.get("z", 0.0)))

		var yaw := float(sp.get("yaw_deg", sp.get("yaw", 0.0)))
		var kind := str(sp.get("kind", "patrol" if sp.has("patrol") else "resident"))

		var body := CharacterBody3D.new()
		body.name = "NPC_%s" % nid
		body.collision_layer = LAYER_NPC
		body.collision_mask = LAYER_WALKABLE | LAYER_SOLID
		body.position = pos
		_actors_root.add_child(body)

		var col := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.28
		cap.height = CHAR_HEIGHT_M
		col.shape = cap
		col.position = Vector3(0.0, CHAR_HEIGHT_M * 0.5, 0.0)
		body.add_child(col)

		var tex: Texture2D = null
		var mat: ShaderMaterial = null
		if _mats != null and _mats.has_method("get_char_sheet_texture"):
			tex = _mats.call("get_char_sheet_texture", char_key) as Texture2D
		if _mats != null and _mats.has_method("make_sprite_shader_mat"):
			mat = _mats.call("make_sprite_shader_mat", tex, 6, 4, 0.0) as ShaderMaterial
		if mat == null:
			var sh := ResourceLoader.load("res://shaders/round25_hd2d_xc2/r25_hd2d_sprite.gdshader") as Shader
			mat = ShaderMaterial.new()
			if sh != null:
				mat.shader = sh

		var actor := R25HD2DSpriteActor.new()
		actor.name = "SpriteActor_%s" % nid
		actor.setup_character(char_key, tex, mat, {"enable_prompt_badge": true})
		actor.set_facing_yaw_deg(yaw)
		body.add_child(actor)

		var waypoints: Array[Vector3] = []
		if sp.has("patrol") and sp["patrol"] is Array:
			for wv in (sp["patrol"] as Array):
				if wv is Vector3:
					waypoints.append(wv as Vector3)
				elif wv is Array and (wv as Array).size() >= 3:
					var wa := wv as Array
					waypoints.append(Vector3(float(wa[0]), float(wa[1]), float(wa[2])))
		if waypoints.size() >= 2:
			kind = "patrol"

		var dlg_id := str(sp.get("dialogue_id", ""))
		var line_txt := str(sp.get("line", FLAVOR_DIALOGUES.get(dlg_id, "")))
		var lines_arr: Array = sp.get("lines", []) as Array
		if lines_arr.is_empty() and RICH_CHAR_DIALOGUES.has(char_key):
			lines_arr = RICH_CHAR_DIALOGUES[char_key]
		elif lines_arr.is_empty() and RICH_CHAR_DIALOGUES.has(nid):
			lines_arr = RICH_CHAR_DIALOGUES[nid]

		var svc := str(sp.get("service", ""))
		if svc.is_empty():
			var sid := str(sp.get("shop_id", ""))
			if sid == "hawk_forge":
				svc = "weapon_shop"
			elif sid == "item_alchemy" or sid == "harbor_market":
				svc = "item_shop"

		var tier_tag := str(sp.get("tier", ""))
		if tier_tag.is_empty():
			if pos.y < 6.5:
				tier_tag = "0m"
			elif pos.y < 18.5:
				tier_tag = "+12m"
			elif pos.y < 31.2:
				tier_tag = "+24m"
			elif pos.y < 41.0:
				tier_tag = "+34m"
			else:
				tier_tag = "+46m"

		spawned_npcs.append({
			"id": nid,
			"name": nname,
			"char_key": char_key,
			"kind": kind,
			"role": str(sp.get("role", "")),
			"service": svc,
			"shop_id": str(sp.get("shop_id", "")),
			"dialogue_id": dlg_id,
			"body": body,
			"actor": actor,
			"home_pos": pos,
			"home_yaw": yaw,
			"patrol": waypoints,
			"patrol_idx": 1 if waypoints.size() > 1 else 0,
			"speed": float(sp.get("speed", 1.35)),
			"line": line_txt,
			"lines": lines_arr,
			"tier": tier_tag,
		})


func _spawn_pigeons(points: Array[Vector3]) -> void:
	var ptex: Texture2D = null
	var pmat: ShaderMaterial = null
	if _mats != null and _mats.has_method("get_char_sheet_texture"):
		ptex = _mats.call("get_char_sheet_texture", "pigeon") as Texture2D
	if ptex == null:
		var p_abs := ProjectSettings.globalize_path("res://assets/round25_hd2d_xc2/sprites/chars/pigeon_sheet.png")
		if FileAccess.file_exists(p_abs):
			var img := Image.load_from_file(p_abs)
			if img != null and not img.is_empty():
				ptex = ImageTexture.create_from_image(img)
	if _mats != null and _mats.has_method("make_sprite_shader_mat"):
		pmat = _mats.call("make_sprite_shader_mat", ptex, 4, 2, 0.0) as ShaderMaterial
	if pmat == null:
		var sh := ResourceLoader.load("res://shaders/round25_hd2d_xc2/r25_hd2d_sprite.gdshader") as Shader
		pmat = ShaderMaterial.new()
		if sh != null:
			pmat.shader = sh

	for i in range(mini(6, points.size())):
		var pt := points[i]
		var holder := Node3D.new()
		holder.name = "PlazaPigeon_%d" % i
		holder.position = pt
		_actors_root.add_child(holder)

		var actor := R25HD2DSpriteActor.new()
		actor.setup_pigeon("pigeon_%d" % i, ptex, pmat, {})
		var yaw := float(i * 67 % 360)
		actor.set_facing_yaw_deg(yaw)
		holder.add_child(actor)

		spawned_pigeons.append({
			"node": holder,
			"actor": actor,
			"home": pt,
			"phase": float(i) * 1.15,
			"yaw": yaw,
			"flutter_t": 0.0,
		})


func update(dt: float, player_active: bool) -> void:
	_step_npcs(dt)
	_step_pigeons(dt)

	if not player_active or _player_ctrl == null or _player_ctrl.player_body == null:
		_set_highlighted_actor(null)
		return

	var modal_busy := is_modal_busy()
	_player_ctrl.set_input_locked(modal_busy)
	if modal_busy:
		_set_highlighted_actor(null)
		return

	_active_prompt = _find_nearest_interactable(_player_ctrl.player_body.global_position)
	var target_actor: R25HD2DSpriteActor = null
	if not _active_prompt.is_empty() and str(_active_prompt.get("kind", "")) == "npc":
		var nd := _active_prompt.get("data", {}) as Dictionary
		target_actor = nd.get("actor", null) as R25HD2DSpriteActor
	_set_highlighted_actor(target_actor)


func _set_highlighted_actor(actor: R25HD2DSpriteActor) -> void:
	if _highlighted_actor == actor:
		return
	if _highlighted_actor != null and is_instance_valid(_highlighted_actor):
		_highlighted_actor.set_interact_highlight(false)
	_highlighted_actor = actor
	if _highlighted_actor != null and is_instance_valid(_highlighted_actor):
		_highlighted_actor.set_interact_highlight(true)


func _step_npcs(dt: float) -> void:
	var ppos := _player_ctrl.player_body.global_position if (_player_ctrl != null and _player_ctrl.player_body != null) else Vector3(9999, 0, 9999)
	for nd in spawned_npcs:
		var nb := nd.get("body", null) as CharacterBody3D
		var actor := nd.get("actor", null) as R25HD2DSpriteActor
		if nb == null or actor == null:
			continue

		if str(nd["kind"]) != "patrol" or (nd["patrol"] as Array).size() < 2:
			var to_p := ppos - nb.global_position
			if Vector2(to_p.x, to_p.z).length() < 3.8 and absf(to_p.y) < 1.8:
				actor.set_facing_dir(to_p)
			else:
				actor.set_facing_yaw_deg(float(nd["home_yaw"]))
			actor.set_motion_state("idle", Vector3.ZERO)
			continue

		if nb.global_position.distance_to(ppos) < 1.9:
			nb.velocity = Vector3.ZERO
			actor.set_facing_dir(ppos - nb.global_position)
			actor.set_motion_state("idle", Vector3.ZERO)
			continue

		var wps: Array = nd["patrol"] as Array
		var idx := int(nd["patrol_idx"]) % wps.size()
		var tgt := wps[idx] as Vector3
		var diff := tgt - nb.global_position
		var h := Vector2(diff.x, diff.z)
		if h.length() < 0.35:
			nd["patrol_idx"] = (idx + 1) % wps.size()
			continue
		var dir := Vector3(h.x, 0.0, h.y).normalized()
		var spd := float(nd["speed"])
		nb.velocity = Vector3(dir.x * spd, 0.0, dir.z * spd)
		nb.move_and_slide()
		actor.set_facing_dir(dir)
		actor.set_motion_state("walk", nb.velocity)


func _step_pigeons(dt: float) -> void:
	var ppos := _player_ctrl.player_body.global_position if (_player_ctrl != null and _player_ctrl.player_body != null) else Vector3(9999, 0, 9999)
	for pd in spawned_pigeons:
		var node := pd["node"] as Node3D
		var actor := pd["actor"] as R25HD2DSpriteActor
		var home := pd["home"] as Vector3
		var phase := float(pd["phase"]) + dt * 1.4
		pd["phase"] = phase

		var d_p := Vector2(node.global_position.x - ppos.x, node.global_position.z - ppos.z).length()
		var flutter := float(pd["flutter_t"])
		if d_p < 1.85 and absf(node.global_position.y - ppos.y) < 1.2:
			flutter = maxf(flutter, 0.85)
		else:
			flutter = maxf(0.0, flutter - dt)
		pd["flutter_t"] = flutter

		var orbit := Vector3(cos(phase * 0.65) * 0.48, 0.0, sin(phase * 0.65) * 0.48)
		var hop_y := absf(sin(phase * 4.5)) * (0.34 if flutter > 0.05 else 0.0)
		var target := home + orbit + Vector3(0.0, hop_y, 0.0)
		var delta := target - node.position
		if Vector2(delta.x, delta.z).length_squared() > 0.0001:
			actor.set_facing_dir(delta)
		node.position = node.position.lerp(target, clampf(dt * 4.0, 0.0, 1.0))
		actor.set_pigeon_flapping(flutter > 0.05)


func _find_nearest_interactable(ppos: Vector3) -> Dictionary:
	var best := {}
	var best_d := 999.0

	# Elevator Car Platform Lift Lever takes immediate priority when standing on deck
	if _cliff_builder != null and _cliff_builder.has_method("get_elevator_state"):
		var es := _cliff_builder.call("get_elevator_state") as Dictionary
		if not es.is_empty() and not bool(es.get("moving", es.get("is_moving", false))):
			var car_c := es.get("platform_pos", es.get("car_center", Vector3(22.0, 0.0, 46.0))) as Vector3
			if absf(ppos.x - car_c.x) < 1.9 and absf(ppos.z - car_c.z) < 1.9 and absf(ppos.y - car_c.y) < 1.3:
				return {"kind": "elev_car", "id": "elev_car", "label": "[E] 升降梯选层（0m / +12m / +24m）", "data": es}

	for cp in elevator_call_anchors:
		var cpos := cp["pos"] as Vector3
		if absf(ppos.y - cpos.y) > 1.9:
			continue
		var dist := ppos.distance_to(cpos)
		var rad := float(cp.get("radius", 2.8))
		if dist <= rad and dist < best_d:
			best_d = dist
			best = {"kind": str(cp.get("kind", "elev_call")), "id": str(cp.get("id", "elev_call")), "label": str(cp.get("label", "[E] 机械升降梯 · 选择楼层")), "data": cp}

	for nd in spawned_npcs:
		var nb := nd["body"] as CharacterBody3D
		if nb == null:
			continue
		if absf(ppos.y - nb.global_position.y) > 1.8:
			continue
		var dist := ppos.distance_to(nb.global_position)
		var nid := str(nd["id"])
		var rad := 3.1 if nid in ["mia", "morris", "hawk", "marta", "owen", "clara", "guard_rain", "harold"] else 2.65
		if dist <= rad and dist < best_d:
			best_d = dist
			var nname := str(nd["name"])
			var lbl := "[E] 与 %s 对话" % nname
			if nid == "hawk" or str(nd["service"]) == "weapon_shop":
				lbl = "[E] 霍克铁匠铺 · 武器锻造"
			elif nid == "marta" or str(nd["service"]) == "inn_rest":
				lbl = "[E] 玛尔塔掌柜 · 30G 休整与传闻"
			elif str(nd.get("shop_id", "")) == "harbor_market":
				lbl = "[E] 河港商业码头铺 · 航海补给"
			elif str(nd["service"]) == "item_shop":
				lbl = "[E] 炼金药铺 · 购买回复药水"
			best = {"kind": "npc", "id": nid, "label": lbl, "data": nd}

	for sd in shop_anchors:
		var sp := sd["pos"] as Vector3
		if absf(ppos.y - sp.y) > 1.9:
			continue
		var dist := ppos.distance_to(sp)
		var rad := float(sd.get("radius", 2.8))
		var eff_dist := dist + (0.45 if str(sd.get("id", "")) == "mia_bakery" and not _mia_greeted_once else 0.0)
		if dist <= rad and eff_dist < best_d:
			best_d = eff_dist
			best = {"kind": "shop", "id": str(sd.get("id", "shop")), "label": str(sd.get("label", "[E] 打开商店")), "data": sd}

	for td in extra_anchors:
		var tp := td["pos"] as Vector3
		if absf(ppos.y - tp.y) > 1.9:
			continue
		var dist := ppos.distance_to(tp)
		var rad := float(td.get("radius", 2.8))
		if dist <= rad and dist < best_d:
			best_d = dist
			best = {"kind": str(td.get("kind", "tavern")), "id": str(td.get("id", "tavern")), "label": str(td.get("label", "[E] 调查")), "data": td}

	return best


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var kc := (event as InputEventKey).keycode
	if _seq_active:
		if Engine.get_process_frames() != _seq_opened_frame:
			if kc in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
				advance_dialogue()
				get_viewport().set_input_as_handled()
			elif kc == KEY_ESCAPE:
				close_active_ui()
				get_viewport().set_input_as_handled()


func _on_interact_pressed() -> void:
	if _seq_active:
		if Engine.get_process_frames() != _seq_opened_frame:
			advance_dialogue()
		return
	if is_modal_busy():
		return
	trigger_interact()


func _on_bag_pressed() -> void:
	if shop_ui == null:
		return
	if shop_ui.is_menu_open():
		if shop_ui.get_active_service() == "bag_equip":
			shop_ui.close_menu()
	elif not _seq_active:
		shop_ui.visible = true
		shop_ui.open_service("bag_equip")


func _on_elevator_floor_selected(stop_idx: int) -> void:
	select_elevator_stop(stop_idx)


func select_elevator_stop(stop_idx: int) -> void:
	if ui_hud != null and ui_hud.is_elevator_menu_open():
		ui_hud.close_elevator_menu()
	if _cliff_builder != null and _cliff_builder.has_method("call_elevator_to_stop"):
		_cliff_builder.call("call_elevator_to_stop", stop_idx)
		var labels: Array[String] = ["0m 河港商业码头", "+12m 崖壁中城栈道", "+24m 台地拱廊主城"]
		var lbl: String = labels[clampi(stop_idx, 0, 2)]
		if ui_hud != null and ui_hud.has_method("show_toast"):
			ui_hud.call("show_toast", "机械升降梯启动 -> %s" % lbl, 2.4)


func trigger_interact() -> Dictionary:
	if _player_ctrl == null or _player_ctrl.player_body == null:
		return {"ok": false, "action": "none"}
	_active_prompt = _find_nearest_interactable(_player_ctrl.player_body.global_position)
	if _active_prompt.is_empty():
		return {"ok": false, "action": "none"}
	return _execute_interaction(_active_prompt)


func interact_with_id(target_id: String) -> Dictionary:
	for nd in spawned_npcs:
		if str(nd["id"]) == target_id or str(nd["char_key"]) == target_id:
			return _execute_interaction({"kind": "npc", "id": str(nd["id"]), "data": nd})
	for sd in shop_anchors:
		if str(sd.get("id", "")) == target_id:
			return _execute_interaction({"kind": "shop", "id": target_id, "data": sd})
	for td in extra_anchors:
		if str(td.get("id", "")) == target_id:
			return _execute_interaction({"kind": str(td.get("kind", "tavern")), "id": target_id, "data": td})
	for cp in elevator_call_anchors:
		if str(cp.get("id", "")) == target_id:
			return _execute_interaction({"kind": "elev_call", "id": target_id, "data": cp})
	if target_id == "elev_car":
		return _execute_interaction({"kind": "elev_car", "id": "elev_car", "data": {}})
	return {"ok": false, "action": "not_found"}


func _execute_interaction(entry: Dictionary) -> Dictionary:
	var kind := str(entry.get("kind", ""))
	if kind in ["elev_call", "elev_car", "elevator_call", "elevator_panel"]:
		var cur_stop := 2
		if _cliff_builder != null and _cliff_builder.has_method("get_elevator_state"):
			var es := _cliff_builder.call("get_elevator_state") as Dictionary
			cur_stop = int(es.get("current_stop", es.get("current_stop_idx", 0)))
		if ui_hud != null:
			ui_hud.open_elevator_menu(cur_stop)
		return {"ok": true, "action": "elevator_menu_opened", "current_stop_idx": cur_stop}

	if kind == "npc":
		var nd := entry["data"] as Dictionary
		var nid := str(nd["id"])
		var ckey := str(nd["char_key"])
		var actor := nd.get("actor", null) as R25HD2DSpriteActor
		if actor != null:
			actor.trigger_speech_bounce()

		if ckey == "morris" or nid == "morris":
			_start_dialogue_sequence(LOCKED_MORRIS_SPEAKER, "morris", LOCKED_MORRIS_LINES, LOCKED_MORRIS_EXPRS)
			return {"ok": true, "action": "morris_locked_dialogue"}
		if ckey == "mia" or nid == "mia":
			_mia_greeted_once = true
			_start_dialogue_sequence(LOCKED_MIA_SPEAKER, "mia", LOCKED_MIA_LINES, LOCKED_MIA_EXPRS)
			return {"ok": true, "action": "mia_locked_dialogue"}
		if ckey == "hawk" or str(nd.get("service", "")) == "weapon_shop":
			_open_shop("weapon_shop")
			return {"ok": true, "action": "weapon_shop"}
		if str(nd.get("shop_id", "")) == "harbor_market":
			_open_shop("item_shop")
			return {"ok": true, "action": "harbor_market_shop"}
		if str(nd.get("service", "")) == "item_shop":
			_open_shop("item_shop")
			return {"ok": true, "action": "item_shop"}
		if ckey == "marta" or str(nd.get("service", "")) == "inn_rest":
			return _trigger_marta_inn_rest()
		if str(nd.get("service", "")) == "guild_bounties":
			_open_shop("guild_bounties")
			return {"ok": true, "action": "guild_bounties"}

		var lines := _collect_npc_lines(nd)
		var exprs: Array[int] = []
		for _i in range(lines.size()):
			exprs.append(0)
		var pid := ckey
		if "guild" in nid or "clerk" in nid:
			pid = "guild_clerk"
		_start_dialogue_sequence(str(nd["name"]), pid, lines, exprs)
		return {"ok": true, "action": "npc_dialogue", "id": nid}

	if kind == "shop":
		var sd := entry["data"] as Dictionary
		var sid := str(sd.get("id", ""))
		var svc := str(sd.get("service", ""))
		if sid == "mia_bakery":
			if not _mia_greeted_once:
				_mia_greeted_once = true
				_start_dialogue_sequence(LOCKED_MIA_SPEAKER, "mia", LOCKED_MIA_LINES, LOCKED_MIA_EXPRS)
				return {"ok": true, "action": "mia_locked_dialogue"}
			_open_shop("item_shop")
			return {"ok": true, "action": "bakery_item_shop"}
		if sid == "harbor_market" or "harbor" in sid:
			_open_shop("item_shop")
			return {"ok": true, "action": "harbor_market_shop"}
		if svc in ["weapon_shop", "item_shop", "alchemy_synth", "inn_service", "guild_bounties", "cathedral_blessing"]:
			_open_shop(svc)
			return {"ok": true, "action": svc}
		if "forge" in sid or "hawk" in sid:
			_open_shop("weapon_shop")
			return {"ok": true, "action": "weapon_shop"}
		if "alchemy" in sid or "potion" in sid or "item" in sid:
			_open_shop("item_shop")
			return {"ok": true, "action": "item_shop"}
		var stall_name := str(sd.get("name", "晨风集市摊位"))
		var stall_msg := str(sd.get("line", FLAVOR_DIALOGUES.get(sid + "_talk", "新鲜果蔬、蜂蜜面包与手工艺风铃摆得满满当当，欢迎随时来逛！")))
		_start_dialogue_sequence(stall_name, "merchant", [stall_msg], [1])
		return {"ok": true, "action": "stall_dialogue", "id": sid}

	if kind in ["tavern_inn_rest", "inn_rest", "tavern", "guild", "guild_lore", "chapel_lore", "summit_lore", "chapel_blessing", "cathedral_blessing", "bounty"]:
		var td := entry["data"] as Dictionary
		var tid := str(td.get("id", ""))
		if "inn" in tid or "marta" in tid or kind == "tavern_inn_rest":
			return _trigger_marta_inn_rest()
		if "bounty" in tid or kind == "bounty":
			_open_shop("guild_bounties")
			return {"ok": true, "action": "guild_bounties"}
		if "blessing" in tid or kind in ["chapel_blessing", "cathedral_blessing"]:
			_open_shop("cathedral_blessing")
			return {"ok": true, "action": "cathedral_blessing"}
		var t_title := str(td.get("name", "晨风大酒馆"))
		var t_line := str(td.get("line", "壁炉松木劈啪作响，2F 回廊与北侧峡谷露台随时向旅人敞开。"))
		var p_id := "clara" if ("chapel" in tid or kind == "chapel_lore") else ("harold" if ("summit" in tid or "windmill" in tid or kind == "summit_lore") else ("guild_clerk" if ("guild" in tid or kind in ["guild", "guild_lore"]) else "marta"))
		_start_dialogue_sequence(t_title, p_id, [t_line], [0])
		return {"ok": true, "action": "lore_dialogue", "id": tid}

	return {"ok": false, "action": "unknown"}


func _trigger_marta_inn_rest() -> Dictionary:
	var gs := get_node_or_null("/root/GameState")
	var msg := "花费 30G 在晨风大酒馆美美休整一晚，全队生命与魔力已完全回复！"
	var ok := true
	if gs != null and gs.has_method("rest_at_inn"):
		var res := gs.call("rest_at_inn", 30) as Dictionary
		ok = bool(res.get("ok", true))
		msg = str(res.get("msg", msg))
		_last_inn_result = res
	if ui_hud != null:
		ui_hud.refresh_party_stats()
	var lines: Array[String] = [
		"欢迎来到晨风大酒馆！22米挑高大厅和二楼观景露台今天都迎着暖风呢，刚出锅的麦酒和烤肉香气扑鼻！",
		msg,
	]
	_start_dialogue_sequence("酒馆掌柜 玛尔塔", "marta", lines, [1, 0])
	return {"ok": ok, "action": "marta_inn_rest", "msg": msg}


func _open_shop(svc: String) -> void:
	if shop_ui == null:
		return
	shop_ui.visible = true
	shop_ui.open_service(svc)


func _collect_npc_lines(nd: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var lv: Variant = nd.get("lines", [])
	if lv is Array:
		for item in (lv as Array):
			var s := str(item).strip_edges()
			if not s.is_empty():
				out.append(s)
	if out.is_empty():
		var single := str(nd.get("line", "")).strip_edges()
		if not single.is_empty():
			out.append(single)
	if out.is_empty():
		out.append("晨风镇今天阳光真暖，从 0m 河港到 +46m 巨风车峰顶都充满生机！")
	return out


func _start_dialogue_sequence(
	speaker: String,
	portrait_id: String,
	lines: Array[String],
	exprs: Array[int]
) -> void:
	if lines.is_empty():
		return
	_seq_active = true
	_seq_speaker = speaker
	_seq_portrait_id = portrait_id
	_seq_lines = lines.duplicate()
	_seq_exprs = exprs.duplicate()
	_seq_idx = 0
	_seq_opened_frame = Engine.get_process_frames()
	_last_dialogue_record = {
		"speaker": speaker,
		"portrait_id": portrait_id,
		"lines": lines.duplicate(),
		"exprs": exprs.duplicate(),
	}
	_show_current_seq_line()


func _show_current_seq_line() -> void:
	if ui_hud == null or _seq_idx >= _seq_lines.size():
		return
	var expr := _seq_exprs[_seq_idx] if _seq_idx < _seq_exprs.size() else 0
	var is_last := (_seq_idx + 1 >= _seq_lines.size())
	var hint := "按 [E / 空格] 关闭 (%d/%d)" % [_seq_idx + 1, _seq_lines.size()] if is_last else "按 [E / 空格] 继续 (%d/%d)" % [_seq_idx + 1, _seq_lines.size()]
	ui_hud.show_dialogue(_seq_speaker, _seq_portrait_id, expr, _seq_lines[_seq_idx], hint)


func advance_dialogue() -> void:
	if not _seq_active:
		return
	_seq_idx += 1
	if _seq_idx >= _seq_lines.size():
		_seq_active = false
		if ui_hud != null:
			ui_hud.hide_dialogue()
	else:
		_show_current_seq_line()


func close_active_ui() -> void:
	_seq_active = false
	if shop_ui != null and shop_ui.is_menu_open():
		shop_ui.close_menu()
	if ui_hud != null and ui_hud.is_elevator_menu_open():
		ui_hud.close_elevator_menu()
	if ui_hud != null and ui_hud.is_dialogue_visible():
		ui_hud.hide_dialogue()


func hide_all_interaction_ui() -> void:
	_seq_active = false
	if shop_ui != null:
		shop_ui.set_hud_visible(false)
		shop_ui.visible = false
	if ui_hud != null:
		ui_hud.close_elevator_menu()
		ui_hud.hide_dialogue()
		ui_hud.hide_interact_prompt()


func is_modal_busy() -> bool:
	if _seq_active:
		return true
	if shop_ui != null and shop_ui.is_menu_open():
		return true
	if ui_hud != null and not ui_hud.is_showcase_preview():
		if ui_hud.is_dialogue_visible() or ui_hud.is_elevator_menu_open():
			return true
	return false


func get_interaction_state() -> Dictionary:
	return {
		"dialogue_active": _seq_active,
		"dialogue_idx": _seq_idx,
		"shop_open": shop_ui != null and shop_ui.is_menu_open(),
		"active_shop": shop_ui.get_active_service() if (shop_ui != null and shop_ui.is_menu_open()) else "",
		"elev_modal_open": ui_hud != null and not ui_hud.is_showcase_preview() and ui_hud.is_elevator_menu_open(),
		"active_prompt": str(_active_prompt.get("label", "")),
		"last_dialogue": _last_dialogue_record.duplicate(true),
		"last_inn_result": _last_inn_result.duplicate(true),
		"npc_count": spawned_npcs.size(),
		"pigeon_count": spawned_pigeons.size(),
	}
