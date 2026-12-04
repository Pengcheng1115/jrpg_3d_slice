extends Node
class_name InteractionManager

## Unified HD-2D 4-Tier Town Interaction Manager (flattened from R26 -> R40).
## - Spawns 24+ harmonized 128px Mip-0 NPC sprites (`BattleSpriteActor` bound to `r39_hd2d_sprite.gdshader`)
##   with opaque-span `world_pixel_size_m` calibrated to `R40_NPC_TARGET_HEIGHTS_M` + 6 Plaza pigeons.
## - Preserves exact 6x4 (768x512) vs 8x4 (1024x512) column counts.
## - Enforces locked Morris ([1, 0, 2, 1]) & Mia ([1, 0, 2, 3]) 8 original Chinese lines verbatim.
## - Single-source-of-truth IME-immune `physical_keycode` dialogue advancement with 80ms anti-bounce.
## - Uses an internal `LegacyShopBridge` node for WindbellCityScene/TownServicesUI handoff (zero voxel_r11 deps).

const LAYER_WALKABLE: int = 1
const LAYER_SOLID: int = 2
const LAYER_NPC: int = 4
const CHAR_HEIGHT_M: float = 1.62

# Locked Original Redline Dialogue: Morris [1, 0, 2, 1] & Mia [1, 0, 2, 3]
const LOCKED_MORRIS_SPEAKER: String = "镇长 莫里斯"
const LOCKED_MORRIS_EXPRS: Array[int] = [1, 0, 2, 1]
const LOCKED_MORRIS_LINES: Array[String] = [
	"欢迎回到晨风镇，艾伦！最近北门外聚集了不少魔物，镇里的商队都暂时停下来了。",
	"你看广场周围——西南边是老酒馆，东北石阶高台上的镇长官邸与风车磨坊今天也在迎风运转呢。",
	"你的同伴莉娜和巴隆已经在北门外先一步侦察了，出发前可以去东南角的面包杂货铺找米娅问问补给。",
	"沿着中央喷泉往北直走穿过石城门就能迎战魔物，祝你们凯旋！",
]

const LOCKED_MIA_SPEAKER: String = "面包坊主 米娅"
const LOCKED_MIA_EXPRS: Array[int] = [1, 0, 2, 3]
const LOCKED_MIA_LINES: Array[String] = [
	"早安，艾伦！刚出炉的蜂蜜面包香气飘满整条街呢，你准备出北门巡逻吗？",
	"我往你的行囊里放好了 4 份治疗草药和 3 瓶魔力以太，战斗中按【道具】就能立刻使用哦。",
	"还有个小诀窍：战斗中全队共享一条【极限槽】，攻击和受伤都会攒满它，100% 时能发动金色合击必杀！",
	"巴隆会用重盾守住前排，莉娜的星辉愈疗能同时治疗全队，快去北门外和他们汇合吧！",
]

const RICH_CHAR_DIALOGUES: Dictionary = {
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

const FLAVOR_DIALOGUES: Dictionary = {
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

const VALID_CHAR_KEYS: Array[String] = [
	"aren", "lina", "mia", "morris", "marta", "hawk", "merchant",
	"bard", "villager_f", "patron_a", "patron_b", "owen", "clara",
	"guard_rain", "harold",
]

const R40_NPC_TARGET_HEIGHTS_M: Dictionary = {
	"hawk": 1.80,
	"guard_rain": 1.74,
	"patron_b": 1.73,
	"merchant": 1.70,
	"owen": 1.69,
	"morris": 1.68,
	"bard": 1.68,
	"harold": 1.67,
	"patron_a": 1.66,
	"marta": 1.62,
	"clara": 1.60,
	"villager_f": 1.58,
	"mia": 1.56,
}

const R40_CHARS_DIR: String = "res://assets/round40_polish_ch1/sprites/chars"
const R40_SPRITE_SHADER_PATH: String = "res://shaders/round41/r41_hd2d_sprite.gdshader"
const R39_SPRITE_SHADER_PATH: String = "res://shaders/round39_world_roads/r39_hd2d_sprite.gdshader"
const R40_DIALOGUE_DEBOUNCE_MSEC: int = 80
const R40_NPC_SIL_FILL: Color = Color(0.28, 0.72, 0.90, 0.24)
const R40_NPC_SIL_RIM: Color = Color(1.0, 0.88, 0.50, 0.72)


class LegacyShopBridge:
	extends Node
	var visible: bool = false
	var _shortcuts_enabled: bool = false
	var _hud_visible: bool = false
	var _menu_open: bool = false
	var _active_service: String = ""
	var _toast_hide_token: int = 0
	var _toast_tween: Tween = null
	var _toast_panel: Control = null

	func is_menu_open() -> bool:
		return _menu_open

	func get_active_service() -> String:
		return _active_service if _menu_open else ""

	func open_service(svc: String) -> void:
		_active_service = svc
		_menu_open = true
		visible = true

	func close_menu() -> void:
		_menu_open = false
		_active_service = ""
		visible = false

	func set_hud_visible(v: bool) -> void:
		_hud_visible = v


var spawned_npcs: Array[Dictionary] = []
var spawned_pigeons: Array[Dictionary] = []
var shop_anchors: Array[Dictionary] = []
var extra_anchors: Array[Dictionary] = []
var elevator_call_anchors: Array[Dictionary] = []
var shop_ui: LegacyShopBridge = null
var ui_hud: UIHud = null

var _actors_root: Node3D = null
var _mats: Object = null
var _player_ctrl: PlayerController = null
var _cliff_builder: Node = null
var _active_prompt: Dictionary = {}
var _highlighted_actor: BattleSpriteActor = null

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

var _r40_last_adv_msec: int = -1
var _r40_adv_count: int = 0
var _r40_bounced_count: int = 0
var _r40_last_adv_source: String = ""
var _r40_span_cache: Dictionary = {}
var _r40_sprite_shader: Shader = null


func setup(
	actors_root: Node3D,
	mats: Object,
	player_ctrl: PlayerController,
	builders: Dictionary,
	hud: UIHud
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
		if ui_hud.is_connected("dialogue_advance_requested", Callable(self, "advance_dialogue")):
			ui_hud.disconnect("dialogue_advance_requested", Callable(self, "advance_dialogue"))
		if ui_hud.has_signal("dialogue_advance_requested") and not ui_hud.is_connected("dialogue_advance_requested", Callable(self, "_on_r40_dialogue_advance_requested")):
			ui_hud.connect("dialogue_advance_requested", Callable(self, "_on_r40_dialogue_advance_requested"))
		if not ui_hud.is_connected("bag_requested", Callable(self, "_on_bag_pressed")):
			ui_hud.connect("bag_requested", Callable(self, "_on_bag_pressed"))
		if not ui_hud.is_connected("elevator_floor_selected", Callable(self, "_on_elevator_floor_selected")):
			ui_hud.connect("elevator_floor_selected", Callable(self, "_on_elevator_floor_selected"))

	var npc_specs: Array[Dictionary] = []
	var seen_npc_ids: Dictionary = {}
	for bkey: String in ["tier0", "tier1", "tier2", "tavern", "tier3"]:
		var b := builders.get(bkey, null) as Node
		if b == null:
			continue
		if b.has_method("get_npc_anchors"):
			for v: Variant in (b.call("get_npc_anchors") as Array):
				if v is Dictionary:
					var d := v as Dictionary
					var nid := str(d.get("id", ""))
					if nid.is_empty() or not seen_npc_ids.has(nid):
						if not nid.is_empty():
							seen_npc_ids[nid] = true
						npc_specs.append(d)
		if b.has_method("get_shop_anchors"):
			for sv: Variant in (b.call("get_shop_anchors") as Array):
				if sv is Dictionary:
					shop_anchors.append(_normalize_anchor(sv as Dictionary, "shop"))
		if b.has_method("get_interact_anchors"):
			for iv: Variant in (b.call("get_interact_anchors") as Array):
				if iv is Dictionary:
					extra_anchors.append(_normalize_anchor(iv as Dictionary, "tavern"))

	_ensure_minimum_24_npcs(npc_specs, seen_npc_ids)
	_spawn_all_npcs(npc_specs)

	if _cliff_builder != null and _cliff_builder.has_method("get_elevator_call_anchors"):
		for ev: Variant in (_cliff_builder.call("get_elevator_call_anchors") as Array):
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
		for pv: Variant in (t2.call("get_pigeon_anchors") as Array):
			if pv is Vector3:
				pigeon_pts.append(pv as Vector3)
	if pigeon_pts.is_empty():
		pigeon_pts = [
			Vector3(-2.6, 26.4, -12.4), Vector3(-3.6, 26.4, -11.2), Vector3(3.8, 26.4, -11.4),
			Vector3(3.3, 26.4, -15.8), Vector3(-3.4, 26.4, -16.6), Vector3(1.8, 26.4, -18.2),
		]
	_spawn_pigeons(pigeon_pts)

	if ui_hud != null:
		ui_hud.set_active_town_refs({
			"player_ctrl": _player_ctrl,
			"interaction_mgr": self,
			"links_builder": _cliff_builder,
			"shop_ui": shop_ui,
		})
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
	_r40_last_adv_msec = -1
	_r40_adv_count = 0
	_r40_bounced_count = 0
	_r40_last_adv_source = ""
	_r40_span_cache.clear()
	for nd: Dictionary in spawned_npcs:
		var b := nd.get("body", null) as Node
		if is_instance_valid(b):
			b.queue_free()
	spawned_npcs.clear()
	for pd: Dictionary in spawned_pigeons:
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
	shop_ui = LegacyShopBridge.new()
	shop_ui.name = "LegacyShopBridge"
	_actors_root.add_child(shop_ui)
	shop_ui.set_hud_visible(false)
	shop_ui._shortcuts_enabled = false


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


func _ensure_r40_sprite_shader() -> Shader:
	if _r40_sprite_shader == null:
		if ResourceLoader.exists(R40_SPRITE_SHADER_PATH):
			_r40_sprite_shader = ResourceLoader.load(R40_SPRITE_SHADER_PATH) as Shader
		elif ResourceLoader.exists(R39_SPRITE_SHADER_PATH):
			_r40_sprite_shader = ResourceLoader.load(R39_SPRITE_SHADER_PATH) as Shader
	return _r40_sprite_shader


func _load_r40_npc_tex_fallback(char_key: String) -> Texture2D:
	var clean_k: String = char_key.strip_edges().to_lower()
	var p40: String = R40_CHARS_DIR.path_join(clean_k + "_sheet.png")
	var abs_p: String = ProjectSettings.globalize_path(p40)
	if FileAccess.file_exists(abs_p):
		var img: Image = Image.load_from_file(abs_p)
		if img != null and not img.is_empty():
			if img.is_compressed():
				img.decompress()
			if img.has_mipmaps():
				img.clear_mipmaps()
			if img.get_format() != Image.FORMAT_RGBA8:
				img.convert(Image.FORMAT_RGBA8)
			var itex: ImageTexture = ImageTexture.create_from_image(img)
			itex.set_meta("r40_tex_path", p40)
			return itex
	if ResourceLoader.exists(p40):
		return ResourceLoader.load(p40) as Texture2D
	return null


func _measure_r40_npc_sheet_span(char_key: String, tex: Texture2D) -> Dictionary:
	var tex_key: String = "%s|%d|%d" % [
		char_key,
		tex.get_width() if tex != null else 0,
		tex.get_height() if tex != null else 0,
	]
	if _r40_span_cache.has(tex_key):
		return (_r40_span_cache[tex_key] as Dictionary).duplicate()

	var cell_h: int = 128
	var cols: int = 6
	var px_h: int = 108
	var foot_y: float = 124.0

	if tex != null:
		var tw: int = tex.get_width()
		var th: int = tex.get_height()
		if th >= 192:
			cell_h = maxi(48, int(round(float(th) / 4.0)))
		else:
			cell_h = mini(128, maxi(16, th))
		if cell_h > 0 and tw >= cell_h:
			cols = maxi(1, int(round(float(tw) / float(cell_h))))
		else:
			cols = 8 if tw >= 700 else 6

		px_h = int(round(float(cell_h) * 0.84))
		foot_y = float(cell_h - 4)

		var img: Image = tex.get_image()
		if img != null and not img.is_empty():
			var cw: int = mini(cell_h, img.get_width())
			var ch: int = mini(cell_h, img.get_height())
			var min_y: int = ch
			var max_y: int = -1
			for py: int in range(ch):
				for px: int in range(cw):
					if img.get_pixel(px, py).a > 0.5:
						if py < min_y:
							min_y = py
						if py > max_y:
							max_y = py
						break
			if max_y >= min_y and (max_y - min_y + 1) >= 16:
				px_h = max_y - min_y + 1
				foot_y = float(max_y + 1)

	var span: Dictionary = {
		"cell_h": cell_h,
		"cols": cols,
		"px_h": px_h,
		"foot_y": foot_y,
	}
	_r40_span_cache[tex_key] = span.duplicate()
	return span


func _spawn_all_npcs(specs: Array[Dictionary]) -> void:
	for sp: Dictionary in specs:
		var nid: String = str(sp.get("id", "npc_%d" % spawned_npcs.size()))
		var nname: String = str(sp.get("name_zh", sp.get("name", nid)))
		var char_key: String = _resolve_char_key(str(sp.get("char_key", sp.get("sprite_key", ""))), nid)
		var pos: Vector3 = Vector3.ZERO
		if sp.has("pos") and sp["pos"] is Vector3:
			pos = sp["pos"] as Vector3
		elif sp.has("pos") and sp["pos"] is Array and (sp["pos"] as Array).size() >= 3:
			var pa: Array = sp["pos"] as Array
			pos = Vector3(float(pa[0]), float(pa[1]), float(pa[2]))
		else:
			pos = Vector3(float(sp.get("x", 0.0)), float(sp.get("y", 0.0)), float(sp.get("z", 0.0)))

		var yaw: float = float(sp.get("yaw_deg", sp.get("yaw", 0.0)))
		# Keep plaza Mayor Morris cleanly clear to the left of Lina in cam02 hero lineup framing.
		if nid == "morris" and absf(pos.x) < 1.2 and pos.z >= 41.5 and pos.z <= 45.5:
			pos = Vector3(-2.6, pos.y, 43.8)
			yaw = 22.0
		var kind: String = str(sp.get("kind", "patrol" if sp.has("patrol") else "resident"))
		var target_h: float = float(R40_NPC_TARGET_HEIGHTS_M.get(char_key, CHAR_HEIGHT_M))

		var body: CharacterBody3D = CharacterBody3D.new()
		body.name = "NPC_%s" % nid
		body.collision_layer = LAYER_NPC
		body.collision_mask = LAYER_WALKABLE | LAYER_SOLID
		body.position = pos
		_actors_root.add_child(body)

		var col: CollisionShape3D = CollisionShape3D.new()
		var cap: CapsuleShape3D = CapsuleShape3D.new()
		cap.radius = 0.28
		cap.height = target_h
		col.shape = cap
		col.position = Vector3(0.0, target_h * 0.5, 0.0)
		body.add_child(col)

		var tex: Texture2D = null
		if _mats != null and _mats.has_method("get_char_sheet_texture"):
			tex = _mats.call("get_char_sheet_texture", char_key) as Texture2D
		if tex == null:
			tex = _load_r40_npc_tex_fallback(char_key)

		var span: Dictionary = _measure_r40_npc_sheet_span(char_key, tex)
		var cell_h: int = int(span.get("cell_h", 128))
		var cols: int = int(span.get("cols", 6))
		var px_h: int = int(span.get("px_h", 108))
		var foot_y: float = float(span.get("foot_y", float(cell_h - 4)))
		var px_size_m: float = clampf(target_h / float(maxi(16, px_h)), 0.008, 0.032)

		var mat: ShaderMaterial = null
		if _mats != null and _mats.has_method("get_battle_sprite_mat"):
			mat = _mats.call("get_battle_sprite_mat", tex, cols, 4, 0.0) as ShaderMaterial
		elif _mats != null and _mats.has_method("make_sprite_shader_mat"):
			mat = _mats.call("make_sprite_shader_mat", tex, cols, 4, 0.0) as ShaderMaterial
		if mat == null:
			mat = ShaderMaterial.new()
		var sh_r39: Shader = _ensure_r40_sprite_shader()
		if sh_r39 != null and mat.shader != sh_r39:
			mat.shader = sh_r39
		if tex != null:
			mat.set_shader_parameter("sprite_tex", tex)

		var actor: BattleSpriteActor = BattleSpriteActor.new()
		actor.name = "SpriteActor_%s" % nid
		actor.setup_character(char_key, tex, mat, {
			"cols": cols,
			"rows": 4,
			"cell_px": Vector2i(cell_h, cell_h),
			"foot_anchor_y_px": foot_y,
			"world_pixel_size_m": px_size_m,
			"shadow_radius": 0.46 if target_h >= 1.72 else 0.42,
			"auto_ground_foot": true,
			"enable_prompt_badge": true,
			"r40_is_hero": false,
			"r40_force_npc": true,
		})
		# Restore exact 6 cols for 768x512 NPC sheets when width >= 700 auto-bumps cols >= 8.
		if int(actor.get("_cols")) != cols:
			actor.set("_cols", cols)
			var amat_v: Variant = actor.get("_mat")
			if amat_v is ShaderMaterial:
				(amat_v as ShaderMaterial).set_shader_parameter("hframes", cols)
			var smat_v: Variant = actor.get("_silhouette_mat")
			if smat_v is ShaderMaterial:
				(smat_v as ShaderMaterial).set_shader_parameter("hframes", cols)
			var bmats_v: Variant = actor.get("_relief_back_mats")
			if bmats_v is Array:
				for bmat_v: Variant in (bmats_v as Array):
					if bmat_v is ShaderMaterial:
						(bmat_v as ShaderMaterial).set_shader_parameter("hframes", cols)
			actor.invalidate_r40_sync()
			if actor.has_method("_sync_r36_shader_uniforms"):
				actor.call("_sync_r36_shader_uniforms")

		actor.scale = Vector3.ONE
		actor.set_facing_yaw_deg(yaw)
		actor.set_silhouette_config(false, R40_NPC_SIL_FILL, R40_NPC_SIL_RIM)
		actor.set_relief_depth_enabled(false)
		actor.set_outline_unify_mode(2)
		actor.apply_r39_contact_shadow()
		actor.set_meta("target_height_m", target_h)
		actor.set_meta("visual_h_m", float(px_h) * px_size_m)
		actor.set_meta("cell_px_h", cell_h)
		actor.set_meta("cols", cols)
		actor.set_meta("world_pixel_size_m", px_size_m)
		actor.set_meta("opaque_px_h", px_h)
		body.add_child(actor)

		var waypoints: Array[Vector3] = []
		if sp.has("patrol") and sp["patrol"] is Array:
			for wv: Variant in (sp["patrol"] as Array):
				if wv is Vector3:
					waypoints.append(wv as Vector3)
				elif wv is Array and (wv as Array).size() >= 3:
					var wa: Array = wv as Array
					waypoints.append(Vector3(float(wa[0]), float(wa[1]), float(wa[2])))
		if waypoints.size() >= 2:
			kind = "patrol"

		var dlg_id: String = str(sp.get("dialogue_id", ""))
		var line_txt: String = str(sp.get("line", FLAVOR_DIALOGUES.get(dlg_id, "")))
		var lines_arr: Array = sp.get("lines", []) as Array
		if lines_arr.is_empty() and RICH_CHAR_DIALOGUES.has(char_key):
			lines_arr = RICH_CHAR_DIALOGUES[char_key]
		elif lines_arr.is_empty() and RICH_CHAR_DIALOGUES.has(nid):
			lines_arr = RICH_CHAR_DIALOGUES[nid]

		var svc: String = str(sp.get("service", ""))
		if svc.is_empty():
			var sid: String = str(sp.get("shop_id", ""))
			if sid == "hawk_forge":
				svc = "weapon_shop"
			elif sid == "item_alchemy" or sid == "harbor_market":
				svc = "item_shop"

		var tier_tag: String = str(sp.get("tier", ""))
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
			"target_height_m": target_h,
			"visual_h_m": float(px_h) * px_size_m,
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
	var p_sh: Shader = _ensure_r40_sprite_shader()
	if pmat == null:
		pmat = ShaderMaterial.new()
	if p_sh != null and pmat.shader != p_sh:
		pmat.shader = p_sh

	for i in range(mini(6, points.size())):
		var pt := points[i]
		var holder := Node3D.new()
		holder.name = "PlazaPigeon_%d" % i
		holder.position = pt
		_actors_root.add_child(holder)

		var actor := BattleSpriteActor.new()
		actor.setup_pigeon("pigeon_%d" % i, ptex, pmat, {})
		actor.set_outline_unify_mode(2)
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
	var target_actor: BattleSpriteActor = null
	if not _active_prompt.is_empty() and str(_active_prompt.get("kind", "")) == "npc":
		var nd := _active_prompt.get("data", {}) as Dictionary
		target_actor = nd.get("actor", null) as BattleSpriteActor
	_set_highlighted_actor(target_actor)


func _set_highlighted_actor(actor: BattleSpriteActor) -> void:
	if _highlighted_actor == actor:
		return
	if _highlighted_actor != null and is_instance_valid(_highlighted_actor):
		_highlighted_actor.set_interact_highlight(false)
	_highlighted_actor = actor
	if _highlighted_actor != null and is_instance_valid(_highlighted_actor):
		_highlighted_actor.set_interact_highlight(true)


func _step_npcs(_dt: float) -> void:
	var ppos := _player_ctrl.player_body.global_position if (_player_ctrl != null and _player_ctrl.player_body != null) else Vector3(9999, 0, 9999)
	for nd in spawned_npcs:
		var nb := nd.get("body", null) as CharacterBody3D
		var actor := nd.get("actor", null) as BattleSpriteActor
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
		var actor := pd["actor"] as BattleSpriteActor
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


func is_sequence_active() -> bool:
	return _seq_active


func request_advance_from_input(source: String = "key") -> bool:
	if not _seq_active:
		return false
	if Engine.get_process_frames() == _seq_opened_frame:
		_r40_bounced_count += 1
		return false
	var now_msec: int = Time.get_ticks_msec()
	if _r40_last_adv_msec >= 0 and (now_msec - _r40_last_adv_msec) < R40_DIALOGUE_DEBOUNCE_MSEC:
		_r40_bounced_count += 1
		return false
	_r40_last_adv_msec = now_msec
	_r40_adv_count += 1
	_r40_last_adv_source = source
	advance_dialogue()
	return true


func _on_r40_dialogue_advance_requested() -> void:
	request_advance_from_input("ui_signal")


func _on_interact_pressed() -> void:
	if _seq_active:
		request_advance_from_input("interact")
		return
	if is_modal_busy():
		return
	trigger_interact()


func _unhandled_input(event: InputEvent) -> void:
	if not _seq_active:
		return
	if not (event is InputEventKey):
		return
	var ke: InputEventKey = event as InputEventKey
	if not ke.pressed or ke.echo:
		return
	# Use physical_keycode first so Chinese IME (keycode == KEY_NONE) never drops [E]/[Space]/[Enter]/[Esc].
	var kc: Key = ke.physical_keycode if ke.physical_keycode != KEY_NONE else ke.keycode
	var vp: Viewport = get_viewport()
	if kc in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		request_advance_from_input("key")
		if vp != null:
			vp.set_input_as_handled()
	elif kc == KEY_ESCAPE:
		if Engine.get_process_frames() != _seq_opened_frame:
			close_active_ui()
		if vp != null:
			vp.set_input_as_handled()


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
		var nb := nd.get("body", null) as CharacterBody3D
		if nb != null and is_instance_valid(nb):
			ensure_dialogue_standoff(nb.global_position, 1.80, 1.86)
		var actor := nd.get("actor", null) as BattleSpriteActor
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


func ensure_dialogue_standoff(
	npc_pos: Vector3,
	min_dist_m: float = 1.80,
	target_dist_m: float = 1.86
) -> bool:
	if _player_ctrl == null or not is_instance_valid(_player_ctrl):
		return false
	var pb: CharacterBody3D = _player_ctrl.player_body
	if pb == null or not is_instance_valid(pb):
		return false
	var ppos: Vector3 = pb.global_position
	if absf(ppos.y - npc_pos.y) > 2.2:
		return false

	# Resolve camera forward & lateral axes on XZ so Aren and NPC always stand cleanly side-by-side visually.
	var cam_f := Vector3(0.0, 0.0, -1.0)
	if _player_ctrl.has_method("get_camera_forward_xz"):
		var cf_v: Variant = _player_ctrl.call("get_camera_forward_xz")
		if cf_v is Vector3:
			var cf: Vector3 = cf_v as Vector3
			cf.y = 0.0
			if cf.length_squared() > 0.001:
				cam_f = cf.normalized()
	elif pb.is_inside_tree():
		var vp_c: Viewport = pb.get_viewport()
		var cam3: Camera3D = vp_c.get_camera_3d() if vp_c != null else null
		if cam3 != null and is_instance_valid(cam3):
			var c_fwd: Vector3 = -cam3.global_transform.basis.z
			c_fwd.y = 0.0
			if c_fwd.length_squared() > 0.001:
				cam_f = c_fwd.normalized()
	var cam_r: Vector3 = cam_f.cross(Vector3.UP).normalized()
	if cam_r.length_squared() < 0.001:
		cam_r = Vector3(1.0, 0.0, 0.0)
	var cam_to_view := Vector2(-cam_f.x, -cam_f.z) # +dep moves slightly toward camera
	var cam_r_xz := Vector2(cam_r.x, cam_r.z)

	var eff_min_dist: float = maxf(min_dist_m, 1.80)
	var eff_target_dist: float = maxf(target_dist_m, 1.86)
	var min_lat_m: float = 1.15
	var away_xz := Vector2(ppos.x - npc_pos.x, ppos.z - npc_pos.z)
	var dist_xz: float = away_xz.length()
	var lat_cur: float = away_xz.dot(cam_r_xz)

	var best_pos: Vector3 = ppos
	var moved_player: bool = false
	var in_tree: bool = pb.is_inside_tree()
	var excl: Array[RID] = []
	if in_tree:
		excl.append(pb.get_rid())

	if dist_xz < eff_min_dist or absf(lat_cur) < min_lat_m:
		var s_lat: float = 1.0 if lat_cur >= -0.05 else -1.0
		var s_dep: float = 1.0 if away_xz.dot(cam_to_view) >= -0.25 else -1.0
		var diag_offsets: Array[Vector2] = [
			Vector2(s_lat * 1.42, s_dep * 1.24),
			Vector2(-s_lat * 1.42, s_dep * 1.24),
			Vector2(s_lat * 1.60, s_dep * 1.00),
			Vector2(-s_lat * 1.60, s_dep * 1.00),
			Vector2(s_lat * 1.42, -s_dep * 1.24),
			Vector2(-s_lat * 1.42, -s_dep * 1.24),
			Vector2(s_lat * 1.88, 0.25),
			Vector2(-s_lat * 1.88, 0.25),
			Vector2(s_lat * 1.32, s_dep * 1.38),
			Vector2(-s_lat * 1.32, s_dep * 1.38),
		]
		var found: bool = false
		for off_v: Vector2 in diag_offsets:
			var lat_off: float = off_v.x
			var dep_off: float = off_v.y
			var step_vec := Vector2(
				cam_r_xz.x * lat_off + cam_to_view.x * dep_off,
				cam_r_xz.y * lat_off + cam_to_view.y * dep_off
			)
			if step_vec.length() < eff_min_dist:
				step_vec = step_vec.normalized() * eff_target_dist
			var wx: float = npc_pos.x + step_vec.x
			var wz: float = npc_pos.z + step_vec.y
			var cand: Vector3 = Vector3(wx, ppos.y, wz)
			if in_tree and _player_ctrl.has_method("_probe_r39_floor_ray"):
				var res: Dictionary = _player_ctrl.call(
					"_probe_r39_floor_ray",
					wx, wz, ppos.y + 0.70, ppos.y - 0.90,
					LAYER_WALKABLE, excl
				) as Dictionary
				if not bool(res.get("hit", false)):
					continue
				var gy: float = float(res.get("y", ppos.y))
				var gn: Vector3 = res.get("normal", Vector3.UP) as Vector3
				if gn.y < 0.65 or absf(gy - ppos.y) > 0.45:
					continue
				cand.y = gy
				if _player_ctrl.has_method("_is_capsule_clear_solid") and not bool(_player_ctrl.call("_is_capsule_clear_solid", pb, cand)):
					continue
				if _player_ctrl.has_method("_is_los_clear_solid") and not bool(_player_ctrl.call("_is_los_clear_solid", ppos, cand)):
					continue
			best_pos = cand
			found = true
			break

		if found:
			pb.velocity = Vector3.ZERO
			pb.global_position = best_pos
			pb.reset_physics_interpolation()
			if _player_ctrl.has_method("_reset_r41_stuck_baseline"):
				_player_ctrl.call("_reset_r41_stuck_baseline", best_pos)
			if _player_ctrl.has_method("_reposition_companions_clear"):
				_player_ctrl.call("_reposition_companions_clear", best_pos, 1.22)
			moved_player = true

	# Nudge any close companions aside so none sit between/on top of NPC & Aren visually
	var comps_v: Variant = _player_ctrl.get("companions")
	if comps_v is Array:
		var side_sign: float = 1.0 if ((best_pos.x - npc_pos.x) * cam_r_xz.x + (best_pos.z - npc_pos.z) * cam_r_xz.y) >= 0.0 else -1.0
		var idx_c: int = 0
		for cv: Variant in (comps_v as Array):
			if not (cv is Dictionary):
				continue
			var cd: Dictionary = cv as Dictionary
			var cb: CharacterBody3D = cd.get("body", null) as CharacterBody3D
			var ca: BattleSpriteActor = cd.get("actor", null) as BattleSpriteActor
			if cb == null or not is_instance_valid(cb):
				continue
			var cp: Vector3 = cb.global_position
			var d_npc := Vector2(cp.x - npc_pos.x, cp.z - npc_pos.z).length()
			var d_plr := Vector2(cp.x - best_pos.x, cp.z - best_pos.z).length()
			var lat_npc: float = absf((cp.x - npc_pos.x) * cam_r_xz.x + (cp.z - npc_pos.z) * cam_r_xz.y)
			if d_npc < 1.50 or d_plr < 1.10 or lat_npc < 0.90:
				var sign_i: float = side_sign if (idx_c % 2 == 0) else -side_sign
				var slot_offsets: Array[Vector2] = [
					Vector2(sign_i * 1.45, -1.05 - 0.35 * float(idx_c)),
					Vector2(sign_i * 1.85, 0.75),
					Vector2(-sign_i * 1.65, -0.95),
				]
				for so: Vector2 in slot_offsets:
					var tx: float = best_pos.x + cam_r_xz.x * so.x + cam_to_view.x * so.y
					var tz: float = best_pos.z + cam_r_xz.y * so.x + cam_to_view.y * so.y
					if Vector2(tx - npc_pos.x, tz - npc_pos.z).length() < 1.50:
						continue
					var cand_c := Vector3(tx, best_pos.y, tz)
					if in_tree and _player_ctrl.has_method("_probe_r39_floor_ray"):
						var cres: Dictionary = _player_ctrl.call(
							"_probe_r39_floor_ray",
							tx, tz, best_pos.y + 0.70, best_pos.y - 0.90,
							LAYER_WALKABLE, excl
						) as Dictionary
						if not bool(cres.get("hit", false)):
							continue
						var cgy: float = float(cres.get("y", best_pos.y))
						var cgn: Vector3 = cres.get("normal", Vector3.UP) as Vector3
						if cgn.y < 0.65 or absf(cgy - best_pos.y) > 0.45:
							continue
						cand_c.y = cgy
						if _player_ctrl.has_method("_is_capsule_clear_solid") and not bool(_player_ctrl.call("_is_capsule_clear_solid", cb, cand_c)):
							continue
					cb.velocity = Vector3.ZERO
					cb.global_position = cand_c
					cb.reset_physics_interpolation()
					if ca != null and is_instance_valid(ca):
						ca.set_facing_dir(npc_pos - cand_c)
						ca.set_motion_state("idle", Vector3.ZERO)
					break
			idx_c += 1

	var aa_v: Variant = _player_ctrl.get("aren_actor")
	if aa_v is BattleSpriteActor and is_instance_valid(aa_v):
		(aa_v as BattleSpriteActor).set_facing_dir(npc_pos - best_pos)
	return moved_player


func _start_dialogue_sequence(
	speaker: String,
	portrait_id: String,
	lines: Array,
	exprs: Array
) -> void:
	if lines.is_empty():
		return
	_r40_last_adv_msec = -1
	_seq_active = true
	_seq_speaker = speaker
	_seq_portrait_id = portrait_id
	_seq_lines.clear()
	for s_v: Variant in lines:
		_seq_lines.append(str(s_v))
	_seq_exprs.clear()
	for e_v: Variant in exprs:
		_seq_exprs.append(int(e_v))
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
	var expr: int = _seq_exprs[_seq_idx] if _seq_idx < _seq_exprs.size() else 0
	var is_last: bool = (_seq_idx + 1 >= _seq_lines.size())
	var hint: String = (
		"点击或按 [E / 空格] 关闭 (%d/%d)" % [_seq_idx + 1, _seq_lines.size()]
		if is_last
		else "点击或按 [E / 空格] 继续 (%d/%d)" % [_seq_idx + 1, _seq_lines.size()]
	)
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


func get_npc_proportion_diagnostics() -> Dictionary:
	var r39_actor_cnt: int = 0
	var r39_shader_ok_cnt: int = 0
	var mip0_ok_cnt: int = 0
	var cell_128_cnt: int = 0
	var heights_match_cnt: int = 0
	var cols_match_cnt: int = 0
	var by_key: Dictionary = {}

	for nd: Dictionary in spawned_npcs:
		var ck: String = str(nd.get("char_key", ""))
		var act_v: Variant = nd.get("actor", null)
		if act_v == null or not is_instance_valid(act_v):
			continue
		if act_v is BattleSpriteActor:
			r39_actor_cnt += 1
		if not (act_v is BattleSpriteActor):
			continue
		var act: BattleSpriteActor = act_v as BattleSpriteActor
		var smat_v: Variant = act.get("_mat")
		var tex: Texture2D = null
		var sh_ok: bool = false
		var hframes_val: int = 0
		if smat_v is ShaderMaterial:
			var sm: ShaderMaterial = smat_v as ShaderMaterial
			if sm.shader != null and ("r39_hd2d_sprite" in sm.shader.resource_path or "r41_hd2d_sprite" in sm.shader.resource_path):
				sh_ok = true
			var st_v: Variant = sm.get_shader_parameter("sprite_tex")
			if st_v is Texture2D:
				tex = st_v as Texture2D
			var hf_v: Variant = sm.get_shader_parameter("hframes")
			if hf_v is int:
				hframes_val = int(hf_v)
		if sh_ok:
			r39_shader_ok_cnt += 1

		var has_mips: bool = true
		if tex != null:
			has_mips = tex.has_mipmaps()
			if not has_mips:
				mip0_ok_cnt += 1

		var cell_px_v: Variant = act.get("_cell_px")
		var cpx: Vector2i = cell_px_v as Vector2i if (cell_px_v is Vector2i) else Vector2i.ZERO
		if cpx.x == 128 and cpx.y == 128:
			cell_128_cnt += 1

		var target_h: float = float(act.get_meta("target_height_m", R40_NPC_TARGET_HEIGHTS_M.get(ck, CHAR_HEIGHT_M)))
		var visual_h: float = float(act.get_meta("visual_h_m", 0.0))
		if absf(visual_h - target_h) <= 0.03:
			heights_match_cnt += 1

		var expect_cols: int = int(act.get_meta("cols", 6))
		if int(act.get("_cols")) == expect_cols and hframes_val == expect_cols:
			cols_match_cnt += 1

		if not by_key.has(ck):
			by_key[ck] = {
				"target_h_m": snappedf(target_h, 0.001),
				"visual_h_m": snappedf(visual_h, 0.001),
				"cell_px": [cpx.x, cpx.y],
				"px_h": int(act.get_meta("opaque_px_h", 0)),
				"world_pixel_size_m": snappedf(float(act.get_meta("world_pixel_size_m", 0.0)), 0.0001),
				"cols": int(act.get("_cols")),
				"hframes": hframes_val,
				"has_mipmaps": has_mips,
				"r39_shader_ok": sh_ok,
			}

	var total_n: int = spawned_npcs.size()
	return {
		"npc_count": total_n,
		"unique_char_keys": by_key.size(),
		"r39_actor_count": r39_actor_cnt,
		"r39_shader_ok_count": r39_shader_ok_cnt,
		"mip0_ok_count": mip0_ok_cnt,
		"cell_128_count": cell_128_cnt,
		"heights_match_count": heights_match_cnt,
		"cols_match_count": cols_match_cnt,
		"all_r39_actors": total_n > 0 and r39_actor_cnt == total_n,
		"all_r39_shaders": total_n > 0 and r39_shader_ok_cnt == total_n,
		"all_mip0": total_n > 0 and mip0_ok_cnt == total_n,
		"all_128_cells": total_n > 0 and cell_128_cnt == total_n,
		"all_heights_calibrated": total_n > 0 and heights_match_cnt == total_n,
		"all_cols_matched": total_n > 0 and cols_match_cnt == total_n,
		"by_key": by_key,
	}


func get_dialogue_diagnostics() -> Dictionary:
	var morris_ok: bool = (
		LOCKED_MORRIS_LINES.size() == 4
		and LOCKED_MORRIS_EXPRS.size() == 4
		and LOCKED_MORRIS_EXPRS[0] == 1
		and LOCKED_MORRIS_EXPRS[1] == 0
		and LOCKED_MORRIS_EXPRS[2] == 2
		and LOCKED_MORRIS_EXPRS[3] == 1
		and LOCKED_MORRIS_LINES[0].begins_with("欢迎回到晨风镇")
	)
	var mia_ok: bool = (
		LOCKED_MIA_LINES.size() == 4
		and LOCKED_MIA_EXPRS.size() == 4
		and LOCKED_MIA_EXPRS[0] == 1
		and LOCKED_MIA_EXPRS[1] == 0
		and LOCKED_MIA_EXPRS[2] == 2
		and LOCKED_MIA_EXPRS[3] == 3
		and LOCKED_MIA_LINES[0].begins_with("早安，艾伦")
	)
	return {
		"seq_active": _seq_active,
		"seq_speaker": _seq_speaker,
		"seq_portrait_id": _seq_portrait_id,
		"seq_idx": _seq_idx,
		"seq_total": _seq_lines.size(),
		"seq_opened_frame": _seq_opened_frame,
		"debounce_msec": R40_DIALOGUE_DEBOUNCE_MSEC,
		"last_adv_msec": _r40_last_adv_msec,
		"last_adv_source": _r40_last_adv_source,
		"advance_count": _r40_adv_count,
		"debounced_count": _r40_bounced_count,
		"ime_physical_keycode_enabled": true,
		"locked_morris_lines_intact": morris_ok,
		"locked_mia_lines_intact": mia_ok,
	}
