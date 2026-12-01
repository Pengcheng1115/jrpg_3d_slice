extends R26InteractionManager
class_name R40InteractionManager

## Round 40 Harmonized 128px NPC Proportions + Root-Cause IME/Anti-Bounce Dialogue Manager.
## - Spawns all town/world NPCs as `R39BattleSpriteActor` bound to `r39_hd2d_sprite.gdshader`
##   with exact opaque-span `world_pixel_size_m` calibrated to `R40_NPC_TARGET_HEIGHTS_M`.
## - Preserves exact 6x4 (768x512) vs 8x4 (1024x512) column counts (guarding against
##   R36BattleSpriteActor's `width >= 700 -> cols >= 8` assumption on 768px 6-col sheets).
## - Single-source-of-truth dialogue input with IME-immune `physical_keycode`,
##   `Engine.get_process_frames() != _seq_opened_frame` guard, and 80ms anti-bounce
##   so 1 key press / click = strictly 1 line advance (0 skipped lines, 0 swallowing).
## - Leaves `LOCKED_MORRIS_LINES` and `LOCKED_MIA_LINES` 100% byte-for-byte untouched.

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
const R40_SPRITE_SHADER_PATH: String = "res://shaders/round39_world_roads/r39_hd2d_sprite.gdshader"
const R40_DIALOGUE_DEBOUNCE_MSEC: int = 80
const R40_NPC_SIL_FILL: Color = Color(0.28, 0.72, 0.90, 0.24)
const R40_NPC_SIL_RIM: Color = Color(1.0, 0.88, 0.50, 0.72)

var _r40_last_adv_msec: int = -1
var _r40_adv_count: int = 0
var _r40_bounced_count: int = 0
var _r40_last_adv_source: String = ""
var _r40_span_cache: Dictionary = {}
var _r40_sprite_shader: Shader = null


func setup(
	actors_root: Node3D,
	mats: Object,
	player_ctrl: R26PlayerController,
	builders: Dictionary,
	hud: R26UIStyleAHUD
) -> void:
	super.setup(actors_root, mats, player_ctrl, builders, hud)
	if ui_hud != null:
		if ui_hud.is_connected("dialogue_advance_requested", Callable(self, "advance_dialogue")):
			ui_hud.disconnect("dialogue_advance_requested", Callable(self, "advance_dialogue"))
		if ui_hud.has_signal("dialogue_advance_requested") and not ui_hud.is_connected("dialogue_advance_requested", Callable(self, "_on_r40_dialogue_advance_requested")):
			ui_hud.connect("dialogue_advance_requested", Callable(self, "_on_r40_dialogue_advance_requested"))


func _clear_existing() -> void:
	_r40_last_adv_msec = -1
	_r40_adv_count = 0
	_r40_bounced_count = 0
	_r40_last_adv_source = ""
	_r40_span_cache.clear()
	super._clear_existing()


func _ensure_r40_sprite_shader() -> Shader:
	if _r40_sprite_shader == null and ResourceLoader.exists(R40_SPRITE_SHADER_PATH):
		_r40_sprite_shader = ResourceLoader.load(R40_SPRITE_SHADER_PATH) as Shader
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

		var actor: R40BattleSpriteActor = R40BattleSpriteActor.new()
		actor.name = "SpriteActor_%s" % nid
		actor.setup_character(char_key, tex, mat, {
			"cols": cols,
			"rows": 4,
			"cell_px": Vector2i(cell_h, cell_h),
			"foot_anchor_y_px": foot_y,
			"world_pixel_size_m": px_size_m,
			"shadow_radius": 0.44 if target_h >= 1.72 else 0.40,
			"auto_ground_foot": true,
			"enable_prompt_badge": true,
			"r40_is_hero": false,
			"r40_force_npc": true,
		})
		# R36BattleSpriteActor forces cols >= 8 whenever width >= 700; restore exact 6 cols for 768x512 NPC sheets.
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
		if actor.has_method("set_silhouette_config"):
			actor.call("set_silhouette_config", false, R40_NPC_SIL_FILL, R40_NPC_SIL_RIM)
		if actor.has_method("set_relief_depth_enabled"):
			actor.call("set_relief_depth_enabled", false)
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


func is_sequence_active() -> bool:
	return _seq_active


func _start_dialogue_sequence(
	speaker: String,
	portrait_id: String,
	lines: Array[String],
	exprs: Array[int]
) -> void:
	_r40_last_adv_msec = -1
	super._start_dialogue_sequence(speaker, portrait_id, lines, exprs)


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
		if act_v is R39BattleSpriteActor:
			r39_actor_cnt += 1
		if not (act_v is R25HD2DSpriteActor):
			continue
		var act: R25HD2DSpriteActor = act_v as R25HD2DSpriteActor
		var smat_v: Variant = act.get("_mat")
		var tex: Texture2D = null
		var sh_ok: bool = false
		var hframes_val: int = 0
		if smat_v is ShaderMaterial:
			var sm: ShaderMaterial = smat_v as ShaderMaterial
			if sm.shader != null and "r39_hd2d_sprite" in sm.shader.resource_path:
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
