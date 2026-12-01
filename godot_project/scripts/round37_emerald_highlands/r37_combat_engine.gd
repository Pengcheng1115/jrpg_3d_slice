extends R36CombatEngine
class_name R37CombatEngine

## Round 37 Combat Engine Extension for Windchime Emerald Valley & Cloudcliff Highlands:
## - Registers exact combat heights & foot anchors for Round 37 species:
##   `mon_boar` (1.18m), `mon_wind_hawk` (1.32m), and `mon_cliff_golem` (2.45m Boss).
## - Enables `guard_stance_enabled` and appropriately scaled target ground runes for
##   `mon_boar` and Lv.13 Unique Boss `mon_cliff_golem` without altering Round 36 files.

const R37_SPECIES_HEIGHT_M: Dictionary = {
	"mon_slime": 0.85,
	"mon_wolf": 1.05,
	"mon_skeleton": 1.64,
	"mon_ruin_knight": 2.05,
	"mon_boar": 1.18,
	"mon_wind_hawk": 1.32,
	"mon_cliff_golem": 2.45,
}


func _get_enemy_visual_h(enemy: Dictionary) -> float:
	var sp: String = str(enemy.get("species_id", "mon_skeleton"))
	var h: float = float(R37_SPECIES_HEIGHT_M.get(sp, 1.64))
	var wmid: String = str(enemy.get("world_monster_id", ""))
	if not wmid.is_empty() and _monster_mgr != null and _monster_mgr.has_method("get_monster_actor"):
		var m_act: Variant = _monster_mgr.call("get_monster_actor", wmid)
		if m_act is Node and is_instance_valid(m_act as Node):
			h = float((m_act as Node).get_meta("visual_h_m", h))
	else:
		var e_act: Variant = enemy.get("actor", null)
		if e_act is Node and is_instance_valid(e_act as Node):
			h = float((e_act as Node).get_meta("visual_h_m", h))
	return h


func _spawn_enemy_sprite_actor(species_id: String, pos: Vector3, fwd: Vector3) -> R25HD2DSpriteActor:
	var actor: R25HD2DSpriteActor = super._spawn_enemy_sprite_actor(species_id, pos, fwd)
	if actor == null or not R37_SPECIES_HEIGHT_M.has(species_id):
		return actor
	if species_id in ["mon_slime", "mon_wolf", "mon_skeleton", "mon_ruin_knight"]:
		return actor

	var tex: Texture2D = null
	if _player_ctrl != null and _player_ctrl.has_method("_resolve_char_sheet_tex"):
		tex = _player_ctrl.call("_resolve_char_sheet_tex", species_id) as Texture2D
	var mats_obj: Variant = _player_ctrl.get("_mats") if _player_ctrl != null else null
	if tex == null and mats_obj is Object and (mats_obj as Object).has_method("get_char_sheet_texture"):
		tex = (mats_obj as Object).call("get_char_sheet_texture", species_id) as Texture2D
	var mat: ShaderMaterial = null
	var sprite_m: Variant = actor.get("_sprite_mesh")
	if sprite_m is MeshInstance3D and (sprite_m as MeshInstance3D).material_override is ShaderMaterial:
		mat = (sprite_m as MeshInstance3D).material_override as ShaderMaterial

	var target_h: float = float(R37_SPECIES_HEIGHT_M.get(species_id, 1.40))
	var fallback_px_h: int = 74
	var shadow_r: float = 0.56
	if species_id == "mon_boar":
		fallback_px_h = 64
		shadow_r = 0.58
	elif species_id == "mon_wind_hawk":
		fallback_px_h = 68
		shadow_r = 0.48
	elif species_id == "mon_cliff_golem":
		fallback_px_h = 88
		shadow_r = 0.88

	var px_h: int = fallback_px_h
	var foot_y: float = 94.0
	if tex != null:
		var img: Image = tex.get_image()
		if img != null and not img.is_empty():
			var cw: int = mini(96, img.get_width())
			var ch: int = mini(96, img.get_height())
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

	var cols_cnt: int = 8 if (tex != null and tex.get_width() >= 700) else 6
	var px_size: float = clampf(target_h / float(maxi(16, px_h)), 0.013, 0.044)
	if mat != null:
		actor.setup_character(species_id, tex, mat, {
			"cols": cols_cnt,
			"rows": 4,
			"cell_px": Vector2i(96, 96),
			"enable_prompt_badge": false,
			"foot_anchor_y_px": foot_y,
			"world_pixel_size_m": px_size,
			"shadow_radius": shadow_r,
			"auto_ground_foot": true,
		})
	actor.set_meta("target_height_m", target_h)
	actor.set_meta("visual_h_m", float(px_h) * px_size)
	_set_n3d_pos(actor, pos)
	actor.set_facing_dir(fwd)
	return actor


func start_encounter(enemy_specs: Array[Dictionary], anchor_pos: Vector3, source_monster_id: String = "") -> bool:
	var ok: bool = super.start_encounter(enemy_specs, anchor_pos, source_monster_id)
	if not ok:
		return false

	for e_rec: Dictionary in _enemies:
		var sp_id: String = str(e_rec.get("species_id", ""))
		if sp_id == "mon_cliff_golem":
			e_rec["guard_stance_enabled"] = true
			e_rec["ring_radius"] = 1.68
		elif sp_id == "mon_boar":
			e_rec["guard_stance_enabled"] = true
			e_rec["ring_radius"] = 1.25
		elif sp_id == "mon_wind_hawk":
			e_rec["ring_radius"] = 1.20
	_update_vfx_rings()
	return true
