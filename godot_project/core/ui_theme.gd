extends RefCounted
class_name UITheme

## Flattened Unified UI Theme & Graphical Icon Library ("Proposal A Lightened" / 风铃金箔手札 · 晴日浅光版).
## Consolidates sunlit Mediterranean vellum + sea-celadon glass theme styling with zero legacy inheritance.
## - Loads `res://data/round42/r42_ui_theme_tokens.json` (`design_A_light`, fallback `res://data/round35/r35_ui_theme_tokens.json`), open-source fonts,
##   hero portraits (`res://assets/round38_heroes/portraits/<hero>_<expr>.png` with legacy fallback),
##   and all 64x64 RGBA PNG icons under `res://assets/round35_xc_systems/icons/`.

const THEME_ID: String = "design_A_light"
const TOKENS_PATH: String = "res://data/round42/r42_ui_theme_tokens.json"
const LEGACY_TOKENS_PATH: String = "res://data/round35/r35_ui_theme_tokens.json"
const ICONS_DIR: String = "res://assets/round35_xc_systems/icons"
const R43_ICONS_DIR: String = "res://assets/round43/icons"
const PORTRAITS_DIR: String = "res://assets/portraits"
const PORTRAITS_FALLBACK_DIR: String = "res://assets/ui_round5/portraits_turn"
const R38_PORTRAITS_DIR: String = "res://assets/round38_heroes/portraits"
const R43_PORTRAITS_DIR: String = "res://assets/round43/portraits"
const R38_HERO_IDS: Array[String] = ["aren", "baron", "lina", "mia"]
const R43_STORY_PORTRAIT_IDS: Array[String] = ["kai", "vera", "lorne", "inspector"]

const FONT_PATH_REGULAR: String = "res://assets/fonts/round5_ui/LXGWWenKaiGB-Regular.ttf"
const FONT_PATH_MEDIUM: String = "res://assets/fonts/round5_ui/LXGWWenKaiGB-Medium.ttf"
const FONT_PATH_NUM_BOLD: String = "res://assets/fonts/round5_ui/Bitter-Bold.ttf"
const FONT_PATH_NUM_EXTRABOLD: String = "res://assets/fonts/round5_ui/Bitter-ExtraBold.ttf"
const FONT_PATH_TITLE: String = "res://assets/fonts/round5_ui/MaShanZheng-Regular.ttf"

# Sunlit Mediterranean Vellum Menu Surfaces & Walnut Ink
const COL_MENU_BG: Color = Color(0.988, 0.973, 0.933, 0.96)        # #FCF8EE @ 0.96
const COL_MENU_ELEVATED: Color = Color(1.0, 0.992, 0.973, 0.98)    # #FFFDF8 @ 0.98
const COL_MENU_SECONDARY: Color = Color(0.961, 0.933, 0.875, 0.95) # #F5EEDF @ 0.95
const COL_MENU_BORDER_AZURE: Color = Color(0.761, 0.651, 0.451, 0.88) # #C2A673 light champagne-gold hairline
const COL_MENU_BORDER_GOLD: Color = Color(0.847, 0.678, 0.353, 1.0)   # #D8AD5A luminous warm gold
const COL_INK_PRIMARY: Color = Color(0.227, 0.169, 0.122, 1.0)     # #3A2B1F crisp warm walnut
const COL_INK_SECONDARY: Color = Color(0.420, 0.325, 0.239, 1.0)   # #6B533D
const COL_INK_MUTED: Color = Color(0.561, 0.459, 0.365, 1.0)       # #8F755D

# Unified Light Vellum Glass Floating HUD Surfaces & Ink
const COL_HUD_BG: Color = Color(0.984, 0.965, 0.918, 0.88)         # #FBF6EA @ 0.88
const COL_HUD_BG_ELEVATED: Color = Color(0.996, 0.984, 0.953, 0.94)# #FEFBF3 @ 0.94
const COL_HUD_RIM_AZURE: Color = Color(0.420, 0.722, 0.769, 0.92)  # #6BB8C4
const COL_HUD_RIM_GOLD: Color = Color(0.835, 0.671, 0.369, 0.96)   # #D5AB5E
const COL_INK_ON_DARK: Color = Color(0.227, 0.169, 0.122, 1.0)     # #3A2B1F walnut ink on light HUD
const COL_INK_ON_DARK_MUTED: Color = Color(0.439, 0.345, 0.259, 1.0) # #705842
const COL_INK_ON_DEEP: Color = Color(0.992, 0.976, 0.937, 1.0)     # #FDF9EF for genuinely dark overlays/cutscenes
const COL_CELADON_FILL: Color = Color(0.867, 0.949, 0.957, 0.96)   # #DDF2F4
const COL_CELADON_HOVER: Color = Color(0.796, 0.918, 0.937, 0.98)  # #CBEAEF
const COL_CELADON_INK: Color = Color(0.106, 0.290, 0.329, 1.0)     # #1B4A54
const COL_TAG_BG: Color = Color(0.969, 0.945, 0.890, 0.96)         # #F7F1E3

# Shared Semantic Accents (Lightened Mediterranean Sea-Celadon & Warm Gold)
const COL_ACCENT_SKY: Color = Color(0.247, 0.616, 0.671, 1.0)      # #3F9DAB
const COL_ACCENT_GOLD: Color = Color(0.769, 0.565, 0.235, 1.0)     # #C4903C
const COL_ACCENT_GOLD_BRIGHT: Color = Color(0.886, 0.733, 0.420, 1.0) # #E2BB6B
const COL_HP_EMERALD: Color = Color(0.220, 0.635, 0.447, 1.0)      # #38A272
const COL_HP_HI: Color = Color(0.420, 0.820, 0.620, 1.0)
const COL_HP_TRACK: Color = Color(0.882, 0.843, 0.765, 0.94)       # #E1D7C3 soft warm parchment track
const COL_RESONANCE_TEAL: Color = Color(0.224, 0.651, 0.722, 1.0)
const COL_RESONANCE_HI: Color = Color(0.482, 0.824, 0.875, 1.0)
const COL_BREAK_CORAL: Color = Color(0.847, 0.412, 0.251, 1.0)
const COL_DANGER_CRIMSON: Color = Color(0.776, 0.286, 0.259, 1.0)
const COL_DELTA_POS: Color = Color(0.165, 0.569, 0.380, 1.0)
const COL_DELTA_NEG: Color = Color(0.769, 0.278, 0.251, 1.0)

const EQUIPMENT_ICON_MAP: Dictionary = {
	# Weapons (16)
	"eq_wpn_wind_blade": "sword_bronze",
	"eq_wpn_oak_warhammer": "hammer_iron",
	"eq_wpn_star_staff": "staff_oak",
	"eq_wpn_wind_bow": "bow_ranger",
	"eq_wpn_windwatch_sword": "sword_windsteel",
	"eq_wpn_windwatch_maul": "hammer_windbell",
	"eq_wpn_starmithril_rod": "staff_archon",
	"eq_wpn_harbor_twinbow": "bow_gale",
	"eq_wpn_ruin_galeblade": "sword_ruin",
	"eq_wpn_ruin_hammer": "hammer_watch",
	"eq_wpn_mythril_edge": "sword_mythril",
	"eq_wpn_cloudcliff_greatsword": "sword_ruin",
	"eq_wpn_galehawk_bow": "bow_gale",
	"eq_wpn_tidebreaker_trident": "sword_windsteel",
	"eq_weapon_red_iron_blade": "sword_bronze",
	"eq_weapon_gale_edge": "sword_mythril",
	# Offhands (11)
	"eq_off_parry_dagger": "offdagger_swift",
	"eq_off_wood_kite": "shield_kite",
	"eq_off_prayer_tome": "grimoire_light",
	"eq_off_bell_quiver": "quiver_wind",
	"eq_off_windwatch_shield": "shield_windbell",
	"eq_off_starmithril_grimoire": "grimoire_star",
	"eq_off_harbor_compass": "dagger_wind",
	"eq_off_ruin_aegis": "shield_buckler",
	"eq_off_emerald_bastion_shield": "shield_windbell",
	"eq_off_coral_aegis_shield": "shield_kite",
	"eq_off_siphon_buckler": "shield_buckler",
	# Head (9)
	"eq_head_traveler_band": "hood_ranger",
	"eq_head_iron_helm": "helm_iron",
	"eq_head_windwatch_circlet": "helm_knight",
	"eq_head_starmithril_tiara": "circlet_star",
	"eq_head_harbor_tricorn": "hat_harbor",
	"eq_head_ruin_crest": "helm_ruin",
	"eq_head_caravan_hood": "hood_ranger",
	"eq_head_fisher_sunhat": "hat_harbor",
	"eq_head_bandit_hood": "hood_ranger",
	# Body (11)
	"eq_body_teal_tunic": "armor_tunic",
	"eq_body_guard_plate": "armor_plate",
	"eq_body_chapel_robe": "robe_cloth",
	"eq_body_windwatch_mail": "armor_windwatch",
	"eq_body_starmithril_vestment": "robe_archon",
	"eq_body_harbor_coat": "coat_harbor",
	"eq_body_ruin_cuirass": "armor_ruin",
	"eq_body_windbell_robe": "robe_archon",
	"eq_body_lighthouse_mantle": "robe_cloth",
	"eq_body_caravan_cloak": "armor_leather",
	"eq_body_moss_mantle": "armor_tunic",
	# Hands (7)
	"eq_hand_leather_bracer": "gloves_leather",
	"eq_hand_starmithril_cuffs": "bracer_wind",
	"eq_hand_ruin_gauntlets": "gauntlet_ruin",
	"eq_hand_iron_vanguard": "gauntlet_steel",
	"eq_hand_linen_wraps": "gloves_silk",
	"eq_hand_coral_gloves": "gloves_silk",
	"eq_hand_red_iron_gauntlets": "gauntlet_steel",
	# Feet (6)
	"eq_feet_travel_boots": "boots_traveler",
	"eq_feet_windwatch_greaves": "boots_gale",
	"eq_feet_harbor_deckboots": "boots_harbor",
	"eq_feet_steel_sabatons": "greaves_iron",
	"eq_feet_caravan_boots": "boots_traveler",
	"eq_feet_mill_windboots": "boots_gale",
	# Accessories (13)
	"eq_acc_copper_bell": "acc_windbell",
	"eq_acc_lucky_charm": "acc_charm",
	"eq_acc_gale_feather": "acc_feather",
	"eq_acc_taunt_emblem": "acc_badge",
	"eq_acc_ruby_brooch": "acc_ruby_brooch",
	"eq_acc_jade_windbell": "acc_jade_bell",
	"eq_acc_seabreeze_ring": "acc_ring",
	"eq_acc_vital_anklet": "acc_anklet",
	"eq_acc_sentinel_seal": "acc_sentinel_seal",
	"eq_acc_abyssal_compass": "acc_compass",
	"eq_acc_caravan_compass": "acc_caravan_compass",
	"eq_acc_pearl_pendant": "acc_pearl_pendant",
	"eq_acc_wind_seal_crest": "acc_wind_crest",
}

const GEM_ICON_MAP: Dictionary = {
	"gem_gale_fang": "gem_teal",
	"gem_iron_bell": "gem_sapphire",
	"gem_star_dew": "gem_gold",
	"gem_crimson_drain": "gem_ruby",
	"gem_break_chisel": "gem_amber",
	"gem_concert_dawn": "gem_pearl",
	"gem_swift_breeze": "gem_emerald",
	"gem_flank_hawkeye": "gem_amber",
	"gem_cancel_echo": "gem_teal",
	"gem_bulwark_gold": "gem_gold",
	"gem_vital_heart": "gem_emerald",
	"gem_ruin_tempest": "gem_amethyst",
}

const ITEM_ICON_MAP: Dictionary = {
	# Consumables (8)
	"item_herb": "item_herb",
	"item_honey_bread": "item_bread",
	"item_hi_potion": "item_hipotion",
	"item_revive_bell": "item_revive",
	"item_mint_salve": "item_potion",
	"item_sea_breeze_tea": "item_tea",
	"item_gold_honey_elixir": "item_elixir",
	"item_highland_elixir": "item_highland_elixir",
	"item_star_nectar": "item_dew",
	# Tactical (6)
	"item_flame_flask": "item_flame_flask",
	"item_gale_bomb": "item_powder",
	"item_frost_crystal": "item_ether",
	"item_thunder_chime": "item_rune",
	"item_smoke_bell": "item_smoke",
	"item_ruin_seal_scroll": "item_rune",
	# Pouch (7)
	"item_pouch_cinnamon_roll": "item_pie",
	"item_pouch_harbor_skewer": "item_skewer",
	"item_pouch_saffron_bun": "item_bread",
	"item_pouch_herb_cheese": "item_pie",
	"item_pouch_roasted_chestnut": "item_oil",
	"item_pouch_starlight_tart": "item_pie",
	"item_pouch_captain_feast": "item_skewer",
	# Material (7)
	"item_mat_slime_gel": "item_dew",
	"item_mat_wolf_fang": "item_claw",
	"item_mat_iron_ore": "item_ore",
	"item_mat_ancient_bone": "item_claw",
	"item_mat_wind_crystal": "item_ether",
	"item_mat_sun_wheat": "item_herb",
	"item_mat_ruin_core": "item_rune",
	# Key (4)
	"item_key_windbell_badge": "acc_badge",
	"item_key_north_pass_permit": "item_key",
	"item_key_harbor_manifest": "item_key",
	"item_key_ruin_tablet": "item_rune",
}

const ART_ICON_MAP: Dictionary = {
	# Aren (7)
	"art_aren_gale_slash": "art_slash",
	"art_aren_break_thrust": "art_pierce",
	"art_aren_back_fang": "art_pierce",
	"art_aren_flame_whirl": "art_whirl",
	"art_aren_windstep": "art_buff",
	"art_aren_sky_cleave": "art_slash",
	"art_aren_talent_tempest": "art_burst",
	# Baron (7)
	"art_baron_war_cry": "art_taunt",
	"art_baron_shield_bash": "art_shield",
	"art_baron_quake_hammer": "art_whirl",
	"art_baron_aegis_vow": "art_shield",
	"art_baron_guard_crush": "art_pierce",
	"art_baron_bastion_slam": "art_whirl",
	"art_baron_talent_citadel": "art_shield",
	# Lina (7)
	"art_lina_star_heal": "art_heal",
	"art_lina_wind_grace": "art_heal",
	"art_lina_holy_lance": "art_pierce",
	"art_lina_sanctuary_bell": "art_buff",
	"art_lina_sunfire_verse": "art_whirl",
	"art_lina_purge_chime": "art_slash",
	"art_lina_talent_chorale": "art_heal",
	# Mia (7)
	"art_mia_gale_arrow": "art_pierce",
	"art_mia_shatter_shot": "art_burst",
	"art_mia_honey_cheer": "art_buff",
	"art_mia_spark_trap": "art_whirl",
	"art_mia_pin_volley": "art_slash",
	"art_mia_herbal_mist": "art_heal",
	"art_mia_talent_hurricane": "art_burst",
}

const ROLE_ICON_MAP: Dictionary = {
	"attacker": "ui_sword_role",
	"defender": "ui_shield_role",
	"healer": "ui_heal_role",
	"support": "ui_bow_role",
}

static var _tokens_loaded: bool = false
static var _all_tokens: Dictionary = {}
static var _theme_tokens: Dictionary = {}
static var _icon_cache: Dictionary = {}
static var _portrait_cache: Dictionary = {}
static var _r38_portrait_cache: Dictionary = {}
static var _font_cache: Dictionary = {}
static var _fallback_tex: Texture2D = null
static var _cached_theme: Theme = null


func _init() -> void:
	_ensure_tokens_loaded()


static func _ensure_tokens_loaded() -> void:
	if _tokens_loaded:
		return
	_tokens_loaded = true
	var load_path: String = TOKENS_PATH if FileAccess.file_exists(TOKENS_PATH) else LEGACY_TOKENS_PATH
	if not FileAccess.file_exists(load_path):
		return
	var raw: String = FileAccess.get_file_as_string(load_path)
	if raw.is_empty():
		return
	var json: JSON = JSON.new()
	if json.parse(raw) == OK and (json.data is Dictionary):
		_all_tokens = json.data as Dictionary
		if _all_tokens.has(THEME_ID) and (_all_tokens[THEME_ID] is Dictionary):
			_theme_tokens = _all_tokens[THEME_ID] as Dictionary
		elif _all_tokens.has("design_B") and (_all_tokens["design_B"] is Dictionary):
			_theme_tokens = _all_tokens["design_B"] as Dictionary


static func _ensure_fallback_tex() -> Texture2D:
	if _fallback_tex != null:
		return _fallback_tex
	var img: Image = Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(COL_ACCENT_SKY)
	_fallback_tex = ImageTexture.create_from_image(img)
	return _fallback_tex


static func _load_tex_safe(res_path: String) -> Texture2D:
	if res_path.is_empty():
		return null
	if FileAccess.file_exists(res_path + ".import") and ResourceLoader.exists(res_path):
		var res: Resource = ResourceLoader.load(res_path)
		if res is Texture2D:
			return res as Texture2D
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img: Image = Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	if ResourceLoader.exists(res_path):
		var res2: Resource = ResourceLoader.load(res_path)
		if res2 is Texture2D:
			return res2 as Texture2D
	return null


static func _load_r38_portrait_tex(res_path: String) -> Texture2D:
	if res_path.is_empty():
		return null
	if FileAccess.file_exists(res_path + ".import") and ResourceLoader.exists(res_path):
		var res: Resource = ResourceLoader.load(res_path)
		if res is Texture2D:
			return res as Texture2D
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img: Image = Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			if img.is_compressed():
				img.decompress()
			if not img.has_mipmaps():
				img.generate_mipmaps()
			return ImageTexture.create_from_image(img)
	if ResourceLoader.exists(res_path):
		var res2: Resource = ResourceLoader.load(res_path)
		if res2 is Texture2D:
			return res2 as Texture2D
	return null


static func _load_font_safe(res_path: String) -> Font:
	if _font_cache.has(res_path):
		return _font_cache[res_path] as Font
	var loaded: Font = null
	if ResourceLoader.exists(res_path):
		var res: Resource = ResourceLoader.load(res_path)
		if res is Font:
			loaded = res as Font
	if loaded == null:
		var abs_path: String = ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_path):
			var ff: FontFile = FontFile.new()
			if ff.load_dynamic_font(abs_path) == OK:
				loaded = ff
	if loaded == null:
		loaded = ThemeDB.fallback_font
	_font_cache[res_path] = loaded
	return loaded


static func _normalize_r38_hero_id(hero_id: String) -> String:
	var clean_id: String = hero_id.strip_edges().to_lower()
	for suffix: String in ["_0", "_1", "_2", "_3"]:
		if clean_id.ends_with(suffix):
			clean_id = clean_id.substr(0, clean_id.length() - suffix.length())
			break
	if clean_id == "church_inspector":
		clean_id = "inspector"
	if clean_id.is_empty():
		clean_id = "aren"
	return clean_id


static func is_r38_hero_portrait(hero_id: String) -> bool:
	return R38_HERO_IDS.has(_normalize_r38_hero_id(hero_id))


static func is_r43_story_portrait(hero_id: String) -> bool:
	return R43_STORY_PORTRAIT_IDS.has(_normalize_r38_hero_id(hero_id))


static func sanitize_zh_display_text(text: String) -> String:
	if text.is_empty():
		return text
	return (
		text.replace("魔攻", "魔力")
		.replace("音律晶石", "风铃晶石")
		.replace("最大生命", "生命")
		.replace("暴击率", "暴击")
	)


static func clear_r38_portrait_cache() -> void:
	_r38_portrait_cache.clear()


func get_tokens() -> Dictionary:
	_ensure_tokens_loaded()
	return _theme_tokens


func get_token_color(color_key: String, fallback: Color = COL_INK_PRIMARY) -> Color:
	_ensure_tokens_loaded()
	var cols: Dictionary = _theme_tokens.get("colors", {}) as Dictionary
	if cols.has(color_key):
		var hex_str: String = String(cols.get(color_key, ""))
		if hex_str.begins_with("#") and (hex_str.length() == 7 or hex_str.length() == 9):
			return Color(hex_str)
	return fallback


func get_font_regular() -> Font:
	return _load_font_safe(FONT_PATH_REGULAR)


func get_font_medium() -> Font:
	return _load_font_safe(FONT_PATH_MEDIUM)


func get_font_num() -> Font:
	return _load_font_safe(FONT_PATH_NUM_BOLD)


func get_font_num_bold() -> Font:
	return _load_font_safe(FONT_PATH_NUM_BOLD)


func get_font_num_extrabold() -> Font:
	return _load_font_safe(FONT_PATH_NUM_EXTRABOLD)


func get_font_title() -> Font:
	return _load_font_safe(FONT_PATH_TITLE)


func get_icon(icon_key: String) -> Texture2D:
	var clean_key: String = icon_key.strip_edges()
	if clean_key.ends_with(".png"):
		clean_key = clean_key.substr(0, clean_key.length() - 4)
	if clean_key.is_empty():
		clean_key = "ui_windbell"

	if _icon_cache.has(clean_key):
		return _icon_cache[clean_key] as Texture2D

	var r43_path: String = R43_ICONS_DIR.path_join(clean_key + ".png")
	var tex: Texture2D = _load_tex_safe(r43_path)
	if tex == null:
		var res_path: String = ICONS_DIR.path_join(clean_key + ".png")
		tex = _load_tex_safe(res_path)
	if tex == null and clean_key != "ui_windbell":
		tex = get_icon("ui_windbell")
	if tex == null:
		tex = _ensure_fallback_tex()
	_icon_cache[clean_key] = tex
	return tex


func resolve_equipment_icon(eq_def: Dictionary) -> Texture2D:
	var eq_id: String = String(eq_def.get("id", eq_def.get("eq_id", "")))
	if eq_id != "" and EQUIPMENT_ICON_MAP.has(eq_id):
		return get_icon(String(EQUIPMENT_ICON_MAP[eq_id]))

	var explicit_key: String = String(eq_def.get("icon_key", ""))
	if explicit_key != "":
		return get_icon(explicit_key)

	var slot: String = String(eq_def.get("slot", ""))
	var name_zh: String = String(eq_def.get("name_zh", ""))
	match slot:
		"weapon":
			if eq_id.contains("hammer") or eq_id.contains("maul") or name_zh.contains("锤"):
				return get_icon("hammer_watch" if eq_id.contains("ruin") else "hammer_iron")
			if eq_id.contains("staff") or eq_id.contains("rod") or name_zh.contains("杖"):
				return get_icon("staff_archon" if eq_id.contains("mithril") else "staff_starlight")
			if eq_id.contains("bow") or name_zh.contains("弓"):
				return get_icon("bow_gale" if eq_id.contains("twin") else "bow_ranger")
			if eq_id.contains("ruin"):
				return get_icon("sword_ruin")
			if eq_id.contains("mythril"):
				return get_icon("sword_mythril")
			return get_icon("sword_windsteel" if eq_id.contains("windwatch") else "sword_bronze")
		"offhand":
			if eq_id.contains("shield") or eq_id.contains("kite") or eq_id.contains("aegis") or name_zh.contains("盾"):
				return get_icon("shield_windbell" if eq_id.contains("windwatch") else "shield_kite")
			if eq_id.contains("tome") or eq_id.contains("grimoire") or name_zh.contains("典"):
				return get_icon("grimoire_star" if eq_id.contains("mithril") else "grimoire_light")
			if eq_id.contains("quiver") or name_zh.contains("箭"):
				return get_icon("quiver_wind")
			if eq_id.contains("compass"):
				return get_icon("dagger_wind")
			return get_icon("offdagger_swift")
		"head":
			if eq_id.contains("tiara") or eq_id.contains("circlet") or name_zh.contains("冠"):
				return get_icon("circlet_star")
			if eq_id.contains("tricorn") or name_zh.contains("帽"):
				return get_icon("hat_harbor")
			if eq_id.contains("ruin"):
				return get_icon("helm_ruin")
			if eq_id.contains("band") or eq_id.contains("hood") or name_zh.contains("带"):
				return get_icon("hood_ranger")
			return get_icon("helm_iron")
		"body":
			if eq_id.contains("robe") or eq_id.contains("vestment") or name_zh.contains("袍"):
				return get_icon("robe_archon" if eq_id.contains("mithril") else "robe_cloth")
			if eq_id.contains("coat") or name_zh.contains("大衣"):
				return get_icon("coat_harbor")
			if eq_id.contains("ruin"):
				return get_icon("armor_ruin")
			if eq_id.contains("windwatch") or eq_id.contains("mail"):
				return get_icon("armor_windwatch")
			if eq_id.contains("plate"):
				return get_icon("armor_plate")
			return get_icon("armor_tunic")
		"hands":
			if eq_id.contains("ruin"):
				return get_icon("gauntlet_ruin")
			if eq_id.contains("vanguard") or eq_id.contains("gauntlet"):
				return get_icon("gauntlet_steel")
			if eq_id.contains("cuffs") or eq_id.contains("mithril"):
				return get_icon("bracer_wind")
			if eq_id.contains("linen") or eq_id.contains("silk"):
				return get_icon("gloves_silk")
			return get_icon("gloves_leather")
		"feet":
			if eq_id.contains("sabatons") or eq_id.contains("steel"):
				return get_icon("greaves_iron")
			if eq_id.contains("deck") or eq_id.contains("harbor"):
				return get_icon("boots_harbor")
			if eq_id.contains("greaves") or eq_id.contains("gale"):
				return get_icon("boots_gale")
			return get_icon("boots_traveler")
		"acc1", "acc2":
			if eq_id.contains("ring") or name_zh.contains("戒"):
				return get_icon("acc_ring")
			if eq_id.contains("bell") or name_zh.contains("铃"):
				return get_icon("acc_windbell")
			if eq_id.contains("brooch") or eq_id.contains("amulet") or name_zh.contains("胸针"):
				return get_icon("acc_amulet")
			if eq_id.contains("emblem") or eq_id.contains("seal") or name_zh.contains("徽") or name_zh.contains("印"):
				return get_icon("acc_badge")
			return get_icon("acc_charm")
	return get_icon("ui_windbell")


func resolve_gem_icon(gem_def: Dictionary) -> Texture2D:
	var explicit_key: String = String(gem_def.get("icon_key", ""))
	if explicit_key != "":
		return get_icon(explicit_key)

	var gem_id: String = String(gem_def.get("id", gem_def.get("gem_id", "")))
	if GEM_ICON_MAP.has(gem_id):
		return get_icon(String(GEM_ICON_MAP[gem_id]))

	var hex_str: String = String(gem_def.get("color_hex", "")).to_upper()
	if hex_str.contains("E05A") or hex_str.contains("FF"):
		return get_icon("gem_ruby")
	if hex_str.contains("F2D0") or hex_str.contains("D6AE"):
		return get_icon("gem_gold")
	if hex_str.contains("E88C") or hex_str.contains("F5A6"):
		return get_icon("gem_amber")
	if hex_str.contains("5C92") or hex_str.contains("54B8"):
		return get_icon("gem_sapphire")
	if hex_str.contains("7CE0") or hex_str.contains("63C4"):
		return get_icon("gem_emerald")
	return get_icon("gem_teal")


func resolve_item_icon(item_def: Dictionary) -> Texture2D:
	var item_id: String = String(item_def.get("id", item_def.get("item_id", "")))
	if ITEM_ICON_MAP.has(item_id):
		return get_icon(String(ITEM_ICON_MAP[item_id]))

	var explicit_key: String = String(item_def.get("icon_key", ""))
	if explicit_key != "":
		return get_icon(explicit_key)

	var cat: String = String(item_def.get("category", ""))
	match cat:
		"consumable":
			if item_id.contains("herb"):
				return get_icon("item_herb")
			if item_id.contains("tea"):
				return get_icon("item_tea")
			if item_id.contains("bread"):
				return get_icon("item_bread")
			if item_id.contains("revive"):
				return get_icon("item_revive")
			if item_id.contains("elixir"):
				return get_icon("item_elixir")
			return get_icon("item_potion")
		"tactical":
			if item_id.contains("flame"):
				return get_icon("item_flame_flask")
			if item_id.contains("smoke"):
				return get_icon("item_smoke")
			if item_id.contains("scroll") or item_id.contains("chime"):
				return get_icon("item_rune")
			return get_icon("item_powder")
		"pouch":
			if item_id.contains("skewer") or item_id.contains("feast"):
				return get_icon("item_skewer")
			if item_id.contains("bun"):
				return get_icon("item_bread")
			return get_icon("item_pie")
		"material":
			if item_id.contains("ore"):
				return get_icon("item_ore")
			if item_id.contains("crystal"):
				return get_icon("item_ether")
			if item_id.contains("fang") or item_id.contains("bone"):
				return get_icon("item_claw")
			if item_id.contains("core"):
				return get_icon("item_rune")
			return get_icon("item_dew")
		"key":
			return get_icon("item_key")
	return get_icon("ui_bag")


func resolve_art_icon(art_def: Dictionary) -> Texture2D:
	var explicit_key: String = String(art_def.get("icon_key", ""))
	if explicit_key != "":
		return get_icon(explicit_key)

	var art_id: String = String(art_def.get("id", art_def.get("art_id", "")))
	if ART_ICON_MAP.has(art_id):
		return get_icon(String(ART_ICON_MAP[art_id]))

	var is_talent: bool = bool(art_def.get("is_talent", false))
	var kind: String = String(art_def.get("kind", "attack"))
	var elem: String = String(art_def.get("element", "phys"))
	var combo: String = String(art_def.get("combo_apply", ""))

	if kind == "heal":
		return get_icon("art_heal")
	if kind == "taunt":
		return get_icon("art_taunt")
	if kind == "buff":
		return get_icon("art_buff") if elem != "holy" else get_icon("art_shield")
	if is_talent or combo == "gale_shatter":
		return get_icon("art_burst")
	if combo == "break" or elem == "holy":
		return get_icon("art_pierce")
	if combo == "topple":
		return get_icon("art_shield")
	if elem == "flame" or elem == "earth":
		return get_icon("art_whirl")
	return get_icon("art_slash")


func resolve_role_icon(role: String) -> Texture2D:
	var clean: String = role.strip_edges().to_lower()
	if ROLE_ICON_MAP.has(clean):
		return get_icon(String(ROLE_ICON_MAP[clean]))
	return get_icon("ui_sword_role")


func _resolve_legacy_portrait(hero_id: String) -> Texture2D:
	var clean_id: String = hero_id.strip_edges().to_lower()
	if clean_id.ends_with("_0"):
		clean_id = clean_id.substr(0, clean_id.length() - 2)
	if clean_id.is_empty():
		clean_id = "aren"

	if _portrait_cache.has(clean_id):
		return _portrait_cache[clean_id] as Texture2D

	var candidates: Array[String] = [
		PORTRAITS_DIR.path_join(clean_id + "_0.png"),
		PORTRAITS_FALLBACK_DIR.path_join(clean_id + ".png"),
	]
	if clean_id.begins_with("mon_"):
		var short_mon: String = clean_id.substr(4)
		candidates.append(PORTRAITS_FALLBACK_DIR.path_join(short_mon + ".png"))
		if short_mon == "skeleton":
			candidates.append(PORTRAITS_FALLBACK_DIR.path_join("skeleton_warrior.png"))
		elif short_mon == "ruin_knight":
			candidates.append(PORTRAITS_FALLBACK_DIR.path_join("ranger_captain.png"))

	var tex: Texture2D = null
	for p: String in candidates:
		tex = _load_tex_safe(p)
		if tex != null:
			break
	if tex == null:
		tex = get_icon("ui_windbell")
	_portrait_cache[clean_id] = tex
	return tex


func _resolve_tiered_portrait(clean_id: String, dir_path: String, expr_idx: int) -> Texture2D:
	var clamped_expr: int = maxi(0, expr_idx)
	var cache_key: String = "%s|%s|%d" % [dir_path, clean_id, clamped_expr]
	if _r38_portrait_cache.has(cache_key):
		return _r38_portrait_cache[cache_key] as Texture2D

	var candidates: Array[String] = []
	if clamped_expr > 0:
		candidates.append(dir_path.path_join("%s_%d.png" % [clean_id, clamped_expr]))
	candidates.append(dir_path.path_join("%s_0.png" % clean_id))
	candidates.append(dir_path.path_join("%s.png" % clean_id))

	for path_candidate: String in candidates:
		var tex: Texture2D = _load_r38_portrait_tex(path_candidate)
		if tex != null:
			_r38_portrait_cache[cache_key] = tex
			return tex
	return null


func resolve_portrait(hero_id: String) -> Texture2D:
	return resolve_portrait_variant(hero_id, 0)


func resolve_portrait_variant(hero_id: String, expr_idx: int = 0) -> Texture2D:
	var clean_id: String = _normalize_r38_hero_id(hero_id)
	var clamped_expr: int = maxi(0, expr_idx)
	if R43_STORY_PORTRAIT_IDS.has(clean_id):
		var r43_tex: Texture2D = _resolve_tiered_portrait(clean_id, R43_PORTRAITS_DIR, clamped_expr)
		if r43_tex != null:
			return r43_tex
	if R38_HERO_IDS.has(clean_id):
		var r38_tex: Texture2D = _resolve_tiered_portrait(clean_id, R38_PORTRAITS_DIR, clamped_expr)
		if r38_tex != null:
			return r38_tex

	if clamped_expr > 0:
		var npc_var_path: String = PORTRAITS_DIR.path_join("%s_%d.png" % [clean_id, clamped_expr])
		var npc_tex: Texture2D = _load_tex_safe(npc_var_path)
		if npc_tex != null:
			return npc_tex
	return _resolve_legacy_portrait(hero_id)


func get_rarity_color(rarity: String) -> Color:
	match rarity.strip_edges().to_lower():
		"uncommon":
			return COL_HP_EMERALD
		"rare":
			return COL_ACCENT_SKY
		"epic":
			return COL_ACCENT_GOLD
		"legendary":
			return COL_BREAK_CORAL
		_:
			return Color(0.655, 0.576, 0.455, 1.0)


func get_rarity_label_zh(rarity: String) -> String:
	match rarity.strip_edges().to_lower():
		"uncommon":
			return "精良"
		"rare":
			return "稀有"
		"epic":
			return "史诗"
		"legendary":
			return "传说"
		_:
			return "普通"


func get_element_color(element: String) -> Color:
	match element.strip_edges().to_lower():
		"wind":
			return COL_RESONANCE_TEAL
		"flame":
			return COL_BREAK_CORAL
		"holy":
			return COL_ACCENT_GOLD
		"earth":
			return Color(0.643, 0.482, 0.306, 1.0)
		_:
			return COL_ACCENT_SKY


func make_hud_glass_style(
	radius: int = 10,
	border_col: Color = COL_HUD_RIM_GOLD,
	bg_alpha: float = 0.88
) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	var base: Color = get_token_color("hud_bg", COL_HUD_BG)
	sb.bg_color = Color(base.r, base.g, base.b, clampf(bg_alpha, 0.05, 1.0))
	sb.border_color = border_col
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(maxi(0, radius))
	sb.shadow_color = Color(0.22, 0.16, 0.10, 0.18)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 2)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	return sb


func make_menu_card_style(radius: int = 12, elevated: bool = false) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	if elevated:
		var elev: Color = get_token_color("menu_bg_elevated", COL_MENU_ELEVATED)
		sb.bg_color = Color(elev.r, elev.g, elev.b, 0.98)
		sb.border_color = get_token_color("menu_border_gold", COL_MENU_BORDER_GOLD)
		sb.shadow_color = Color(0.22, 0.16, 0.10, 0.14)
		sb.shadow_size = 7
		sb.shadow_offset = Vector2(0, 3)
	else:
		var card: Color = get_token_color("menu_bg_primary", COL_MENU_BG)
		sb.bg_color = Color(card.r, card.g, card.b, 0.96)
		sb.border_color = get_token_color("menu_border_azure", COL_MENU_BORDER_AZURE)
		sb.shadow_color = Color(0.22, 0.16, 0.10, 0.08)
		sb.shadow_size = 4
		sb.shadow_offset = Vector2(0, 2)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(maxi(0, radius))
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 12.0
	sb.content_margin_bottom = 12.0
	return sb


func make_menu_slot_style(rarity: String = "common", selected: bool = false) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	if selected:
		sb.bg_color = Color(1.0, 0.969, 0.875, 0.98)  # #FFF7DF warm honey-cream
		sb.border_color = COL_MENU_BORDER_GOLD
		sb.set_border_width_all(2)
		sb.shadow_color = Color(0.847, 0.678, 0.353, 0.22)
		sb.shadow_size = 5
	else:
		sb.bg_color = COL_MENU_ELEVATED
		var r_key: String = rarity.strip_edges().to_lower()
		sb.border_color = COL_MENU_BORDER_AZURE if (r_key.is_empty() or r_key == "common") else get_rarity_color(rarity)
		sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 8.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	return sb


func make_button_style(primary: bool = false, hovered: bool = false, pressed: bool = false) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	if primary:
		# Soft pale sea-celadon fill; callers must pair with COL_CELADON_INK (#1B4A54)
		if pressed:
			sb.bg_color = Color(0.714, 0.878, 0.906, 1.0)   # #B6E0E7
			sb.border_color = COL_ACCENT_GOLD
		elif hovered:
			sb.bg_color = COL_CELADON_HOVER                 # #CBEAEF
			sb.border_color = COL_HUD_RIM_GOLD              # #D5AB5E
		else:
			sb.bg_color = COL_CELADON_FILL                  # #DDF2F4
			sb.border_color = Color(0.369, 0.667, 0.714, 0.95) # #5EAAB6
		sb.set_border_width_all(1)
	else:
		# Bright warm ivory; callers pair with COL_INK_PRIMARY (#3A2B1F)
		if pressed:
			sb.bg_color = Color(0.949, 0.886, 0.745, 0.98)  # #F2E2BE
			sb.border_color = COL_ACCENT_GOLD
		elif hovered:
			sb.bg_color = Color(0.984, 0.941, 0.851, 0.98)  # #FBF0D9
			sb.border_color = COL_MENU_BORDER_GOLD          # #D8AD5A
		else:
			sb.bg_color = COL_MENU_ELEVATED                 # #FFFDF8
			sb.border_color = COL_MENU_BORDER_AZURE         # #C2A673
		sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 7.0
	sb.content_margin_bottom = 7.0
	return sb


func build_theme() -> Theme:
	if _cached_theme != null:
		return _cached_theme

	var th: Theme = Theme.new()
	th.default_font = get_font_medium()
	th.default_font_size = 16

	th.set_color("font_color", "Label", COL_INK_PRIMARY)
	th.set_color("default_color", "RichTextLabel", COL_INK_PRIMARY)

	th.set_stylebox("panel", "Panel", make_menu_card_style(12, false))
	th.set_stylebox("panel", "PanelContainer", make_menu_card_style(12, false))

	th.set_stylebox("normal", "Button", make_button_style(false, false, false))
	th.set_stylebox("hover", "Button", make_button_style(false, true, false))
	th.set_stylebox("pressed", "Button", make_button_style(false, false, true))
	th.set_stylebox("focus", "Button", make_button_style(false, true, false))
	var btn_dis: StyleBoxFlat = make_button_style(false, false, false)
	btn_dis.bg_color = Color(0.933, 0.902, 0.835, 0.65)
	btn_dis.border_color = Color(0.761, 0.651, 0.451, 0.45)
	th.set_stylebox("disabled", "Button", btn_dis)
	th.set_color("font_color", "Button", COL_INK_PRIMARY)
	th.set_color("font_hover_color", "Button", COL_INK_PRIMARY)
	th.set_color("font_pressed_color", "Button", COL_INK_PRIMARY)
	th.set_color("font_focus_color", "Button", COL_INK_PRIMARY)
	th.set_color("font_disabled_color", "Button", COL_INK_MUTED)

	var pb_bg: StyleBoxFlat = StyleBoxFlat.new()
	pb_bg.bg_color = COL_HP_TRACK
	pb_bg.border_color = COL_MENU_BORDER_AZURE
	pb_bg.set_border_width_all(1)
	pb_bg.set_corner_radius_all(4)
	var pb_fill: StyleBoxFlat = StyleBoxFlat.new()
	pb_fill.bg_color = COL_HP_EMERALD
	pb_fill.set_corner_radius_all(4)
	th.set_stylebox("background", "ProgressBar", pb_bg)
	th.set_stylebox("fill", "ProgressBar", pb_fill)
	th.set_color("font_color", "ProgressBar", COL_INK_PRIMARY)

	_cached_theme = th
	return th


func apply_global_theme(root_ctrl: Control) -> void:
	if root_ctrl == null:
		return
	root_ctrl.theme = build_theme()
