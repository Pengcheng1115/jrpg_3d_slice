extends Node3D
class_name BattleVfxManager

## Original Morningwind Hamlet 3D Battle VFX Manager
## Handles shader pre-warming, curved slash trails, directional hit sparks,
## original astrolabe magic circles, 5 distinct 3D+shader elemental hit effects,
## healing motes, monster death dissolve, and real-clock hitstop watchdog.

const SLASH_SHADER_PATH := "res://shaders/vfx_slash_trail.gdshader"
const MAGIC_CIRCLE_SHADER_PATH := "res://shaders/vfx_magic_circle.gdshader"
const ELEMENTAL_SHADER_PATH := "res://shaders/vfx_elemental.gdshader"
const TOON_SHADER_PATH := "res://shaders/jrpg_toon.gdshader"
const OUTLINE_SHADER_PATH := "res://shaders/jrpg_outline.gdshader"

const ELEMENTAL_NORMAL_SCALE := 1.42
const MAGIC_CIRCLE_NORMAL_SCALE := 1.32

const ELEMENT_COLORS := {
	"wind": {"main": Color("#47B89A"), "accent": Color("#F5E28C")},
	"fire": {"main": Color("#E84E27"), "accent": Color("#FFC44D")},
	"ice": {"main": Color("#4AB8F2"), "accent": Color("#E6FAFF")},
	"lightning": {"main": Color("#9B6BFF"), "accent": Color("#FFE85C")},
	"light": {"main": Color("#F5C760"), "accent": Color("#FFFCE6")},
	"dark": {"main": Color("#814EC7"), "accent": Color("#DDB0FF")},
}

var _slash_shader: Shader = null
var _circle_shader: Shader = null
var _elemental_shader: Shader = null
var _toon_shader: Shader = null
var _outline_shader: Shader = null
var _unshaded_vfx_shader: Shader = null

var _slash_ribbon_mesh: ArrayMesh = null
var _circle_quad_mesh: ArrayMesh = null
var _ring_mesh: ArrayMesh = null
var _wind_funnel_mesh: ArrayMesh = null
var _wind_blade_mesh: ArrayMesh = null
var _fire_pillar_mesh: ArrayMesh = null
var _ice_crystal_mesh: ArrayMesh = null
var _light_column_mesh: ArrayMesh = null
var _starburst_mesh: ArrayMesh = null
var _particle_diamond_mesh: ArrayMesh = null
var _particle_sphere_mesh: SphereMesh = null
var _burst_pool: Array[CPUParticles3D] = []

var _resources_ready: bool = false
var _warmed_up: bool = false

# Real-clock hitstop state & watchdog
var _hitstop_active: bool = false
var _hitstop_end_usec: int = 0
var _hitstop_token: int = 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_ensure_resources()


func _exit_tree() -> void:
	if _hitstop_active:
		_hitstop_active = false
		Engine.time_scale = 1.0
	for p in _burst_pool:
		if p != null and is_instance_valid(p) and p.get_parent() == null:
			p.queue_free()
	_burst_pool.clear()


func _process(_delta: float) -> void:
	if _hitstop_active and Time.get_ticks_usec() >= _hitstop_end_usec:
		_restore_hitstop_now()


## Preloads all VFX shaders, builds shared meshes, and draws a tiny sub-pixel warmup rig inside the camera frustum
## so Vulkan compiles pipeline states during battle startup rather than mid-combat.
func warm_up(viewport: Viewport) -> void:
	_ensure_resources()
	if _warmed_up:
		return
	_warmed_up = true

	var cam: Camera3D = viewport.get_camera_3d() if viewport != null else get_viewport().get_camera_3d()
	var anchor_pos := Vector3(0.0, 1.2, 0.0)
	if cam != null:
		anchor_pos = cam.global_position - cam.global_basis.z * 2.4

	var rig := Node3D.new()
	rig.name = "VfxShaderWarmupRig"
	rig.position = anchor_pos
	rig.scale = Vector3.ONE * 0.0005
	add_child(rig)

	if _slash_shader != null:
		var smat := ShaderMaterial.new()
		smat.shader = _slash_shader
		smat.set_shader_parameter("u_progress", 0.45)
		_add_warmup_mesh(rig, _slash_ribbon_mesh, smat)

	if _circle_shader != null:
		var cmat := ShaderMaterial.new()
		cmat.shader = _circle_shader
		cmat.set_shader_parameter("u_progress", 0.45)
		_add_warmup_mesh(rig, _circle_quad_mesh, cmat)

	if _elemental_shader != null:
		var bolt_warmup := _create_lightning_bolt_mesh(2.6, 0.16)
		var mode_meshes := [_wind_funnel_mesh, _fire_pillar_mesh, _ice_crystal_mesh, bolt_warmup, _light_column_mesh]
		for m_idx in range(5):
			var emat := ShaderMaterial.new()
			emat.shader = _elemental_shader
			emat.set_shader_parameter("u_mode", m_idx)
			emat.set_shader_parameter("u_progress", 0.45)
			_add_warmup_mesh(rig, mode_meshes[m_idx], emat)
		if _wind_blade_mesh != null:
			var wbmat := ShaderMaterial.new()
			wbmat.shader = _elemental_shader
			wbmat.set_shader_parameter("u_mode", 0)
			wbmat.set_shader_parameter("u_progress", 0.45)
			_add_warmup_mesh(rig, _wind_blade_mesh, wbmat)

	if _ring_mesh != null:
		_add_warmup_mesh(rig, _ring_mesh, _make_unshaded_mat(Color.WHITE, 1.8, 0.7))
	if _starburst_mesh != null:
		_add_warmup_mesh(rig, _starburst_mesh, _make_unshaded_mat(Color("#FFF5C4"), 1.5, 0.6))
	if _particle_sphere_mesh != null:
		_add_warmup_mesh(rig, _particle_sphere_mesh, _make_unshaded_mat(Color("#FFE28A"), 2.0, 0.8))

	if _toon_shader != null:
		var tmat := ShaderMaterial.new()
		tmat.shader = _toon_shader
		tmat.set_shader_parameter("dissolve_amount", 0.5)
		if _outline_shader != null:
			var omat := ShaderMaterial.new()
			omat.shader = _outline_shader
			omat.set_shader_parameter("dissolve_amount", 0.5)
			tmat.next_pass = omat
		_add_warmup_mesh(rig, _particle_diamond_mesh, tmat)

	# Warm all 3 CPUParticles3D emission shapes & both particle meshes (diamond + sphere) on startup
	var p_cone := _create_gpu_burst(4, 0.14, Color("#FFD166"), Vector3(0, 1, 0), 45.0, 0.5, 1.0, Vector3.ZERO, 0.08, 0.12, true)
	rig.add_child(p_cone)
	p_cone.emitting = true

	var p_ring := _create_gpu_burst(4, 0.14, Color("#56E390"), Vector3(0, 1, 0), 18.0, 0.5, 1.0, Vector3.ZERO, 0.06, 0.10, false)
	p_ring.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p_ring.emission_ring_radius = 0.5
	p_ring.emission_ring_inner_radius = 0.2
	p_ring.emission_ring_height = 0.05
	p_ring.emission_ring_axis = Vector3.UP
	rig.add_child(p_ring)
	p_ring.emitting = true

	var p_box := _create_gpu_burst(4, 0.14, Color("#FF9E2C"), Vector3(0, 1, 0), 32.0, 0.5, 1.0, Vector3.ZERO, 0.06, 0.10, true)
	p_box.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p_box.emission_box_extents = Vector3(0.3, 0.3, 0.3)
	rig.add_child(p_box)
	p_box.emitting = true

	if is_inside_tree():
		get_tree().create_timer(0.35, true, false, true).timeout.connect(func():
			_recycle_or_free(rig)
		)


func _add_warmup_mesh(parent: Node3D, mesh: Mesh, mat: Material) -> void:
	if mesh == null:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


## Spawns a curved sweeping weapon slash ribbon oriented along forward_dir with configurable roll tilt.
func spawn_slash_trail(origin_pos: Vector3, forward_dir: Vector3, color: Color, tilt_deg: float = -22.0, radius: float = 1.25, duration: float = 0.24) -> void:
	_ensure_resources()
	if _slash_shader == null or _slash_ribbon_mesh == null:
		return

	var fwd := Vector3(forward_dir.x, 0.0, forward_dir.z)
	if fwd.length_squared() < 0.0001:
		fwd = Vector3(-1.0, 0.0, 0.0)
	fwd = fwd.normalized()

	var root := Node3D.new()
	root.name = "SlashTrailVfx"
	add_child(root)
	root.global_position = origin_pos
	root.look_at(origin_pos + fwd, Vector3.UP)
	root.rotate_object_local(Vector3.FORWARD, deg_to_rad(tilt_deg))
	root.scale = Vector3.ONE * maxf(radius, 0.25)

	var mat := ShaderMaterial.new()
	mat.shader = _slash_shader
	mat.set_shader_parameter("u_progress", 0.0)
	mat.set_shader_parameter("u_color_primary", color)
	mat.set_shader_parameter("u_color_core", color.lerp(Color("#FFFBE6"), 0.72))
	mat.set_shader_parameter("u_intensity", 2.25)

	var mi := MeshInstance3D.new()
	mi.mesh = _slash_ribbon_mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

	var dur := maxf(duration, 0.08)
	var tw := create_tween()
	tw.tween_method(func(t: float):
		if is_instance_valid(mat):
			mat.set_shader_parameter("u_progress", t)
	, 0.0, 1.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.finished.connect(root.queue_free)


## Spawns crisp directional hit sparks + expanding shockwave ring + center flash core.
func spawn_hit_sparks(world_pos: Vector3, color: Color, is_heavy: bool = false) -> void:
	_ensure_resources()
	var holder := Node3D.new()
	holder.name = "HitSparksVfx"
	add_child(holder)
	holder.global_position = world_pos

	var spark_count := 24 if is_heavy else 15
	var v_min := 4.0 if is_heavy else 2.8
	var v_max := 8.8 if is_heavy else 5.8
	var s_min := 0.06 if is_heavy else 0.045
	var s_max := 0.14 if is_heavy else 0.095
	var particles := _create_gpu_burst(
		spark_count, 0.36 if is_heavy else 0.28,
		color.lerp(Color.WHITE, 0.25),
		Vector3(0.0, 0.55, 0.0), 165.0,
		v_min, v_max, Vector3(0.0, -6.5, 0.0),
		s_min, s_max, true
	)
	holder.add_child(particles)
	particles.emitting = true

	# Expanding shockwave ring tilted slightly toward camera
	if _ring_mesh != null:
		var ring_mat := _make_unshaded_mat(color.lerp(Color("#FFF7DC"), 0.45), 2.1, 0.92)
		var ring_mi := MeshInstance3D.new()
		ring_mi.mesh = _ring_mesh
		ring_mi.material_override = ring_mat
		ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring_mi.rotation_degrees = Vector3(68.0, _rng.randf_range(-25.0, 25.0), 0.0)
		ring_mi.scale = Vector3.ONE * 0.20
		holder.add_child(ring_mi)

		var target_r := 1.65 if is_heavy else 1.08
		var ring_dur := 0.26 if is_heavy else 0.20
		var rtw := create_tween()
		rtw.tween_property(ring_mi, "scale", Vector3.ONE * target_r, ring_dur).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		rtw.parallel().tween_method(func(a: float):
			if is_instance_valid(ring_mat):
				ring_mat.set_shader_parameter("u_alpha", a)
		, 0.92, 0.0, ring_dur)

	# Quick bright impact flash core
	if _particle_sphere_mesh != null:
		var flash_mat := _make_unshaded_mat(color.lerp(Color.WHITE, 0.72), 2.5, 0.95)
		var flash_mi := MeshInstance3D.new()
		flash_mi.mesh = _particle_sphere_mesh
		flash_mi.material_override = flash_mat
		flash_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flash_mi.scale = Vector3.ONE * (0.42 if is_heavy else 0.26)
		holder.add_child(flash_mi)

		var ftw := create_tween()
		ftw.tween_property(flash_mi, "scale", Vector3.ONE * (0.95 if is_heavy else 0.58), 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		ftw.parallel().tween_method(func(a: float):
			if is_instance_valid(flash_mat):
				flash_mat.set_shader_parameter("u_alpha", a)
		, 0.95, 0.0, 0.14)

	get_tree().create_timer(0.55, true, false, true).timeout.connect(func():
		_recycle_or_free(holder)
	)


func _compute_elemental_scale(world_pos: Vector3) -> float:
	var vp := get_viewport()
	var cam := vp.get_camera_3d() if vp != null else null
	if cam == null:
		return ELEMENTAL_NORMAL_SCALE
	var d := cam.global_position.distance_to(world_pos)
	var t := clampf((d - 5.2) / 2.6, 0.0, 1.0)
	return lerpf(1.32, ELEMENTAL_NORMAL_SCALE, t)


## Spawns an original Morningwind astrolabe & compass-rose floor sigil under the caster's feet.
func spawn_magic_circle(world_foot_pos: Vector3, element_tag: String, duration: float = 1.05, radius: float = 1.18) -> Node3D:
	_ensure_resources()
	var elem := _normalize_element(element_tag)
	var pal: Dictionary = ELEMENT_COLORS.get(elem, ELEMENT_COLORS["wind"])
	var main_col: Color = pal["main"]
	var accent_col: Color = pal["accent"]
	var view_scale := lerpf(1.12, MAGIC_CIRCLE_NORMAL_SCALE, clampf((_compute_elemental_scale(world_foot_pos) - 1.32) / maxf(ELEMENTAL_NORMAL_SCALE - 1.32, 0.01), 0.0, 1.0))
	var scaled_radius := radius * view_scale

	var root := Node3D.new()
	root.name = "MorningwindMagicCircle_" + elem
	add_child(root)
	root.global_position = world_foot_pos + Vector3(0.0, 0.04, 0.0)

	if _circle_shader != null and _circle_quad_mesh != null:
		var cmat := ShaderMaterial.new()
		cmat.shader = _circle_shader
		cmat.set_shader_parameter("u_progress", 0.0)
		cmat.set_shader_parameter("u_color_main", main_col)
		cmat.set_shader_parameter("u_color_accent", accent_col)
		cmat.set_shader_parameter("u_intensity", 2.15)
		cmat.set_shader_parameter("u_spin_speed", 1.15)

		var quad := MeshInstance3D.new()
		quad.mesh = _circle_quad_mesh
		quad.material_override = cmat
		quad.scale = Vector3.ONE * maxf(scaled_radius, 0.4)
		quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(quad)

		var dur := maxf(duration, 0.25)
		var tw := create_tween()
		tw.tween_method(func(t: float):
			if is_instance_valid(cmat):
				cmat.set_shader_parameter("u_progress", t)
		, 0.0, 1.0, dur)
		tw.finished.connect(func():
			_recycle_or_free(root)
		)

	# Subtle rising outer aura ring + rune motes for dimensional read
	if _ring_mesh != null:
		var rmat := _make_unshaded_mat(accent_col, 1.85, 0.65)
		var ring := MeshInstance3D.new()
		ring.mesh = _ring_mesh
		ring.material_override = rmat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.scale = Vector3.ONE * (scaled_radius * 0.85)
		ring.position.y = 0.05
		root.add_child(ring)

		var dur_r := maxf(duration, 0.25)
		var rtw := create_tween()
		rtw.tween_property(ring, "scale", Vector3.ONE * (scaled_radius * 1.12), dur_r * 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		rtw.parallel().tween_property(ring, "position:y", 0.24, dur_r * 0.75)
		rtw.parallel().tween_method(func(a: float):
			if is_instance_valid(rmat):
				rmat.set_shader_parameter("u_alpha", a)
		, 0.65, 0.0, dur_r)

	var motes := _create_gpu_burst(
		14, clampf(duration * 0.85, 0.45, 1.1),
		accent_col, Vector3(0.0, 1.0, 0.0), 18.0,
		0.75, 1.55, Vector3(0.0, 0.35, 0.0),
		0.035, 0.070, true
	)
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	motes.emission_ring_radius = scaled_radius * 0.78
	motes.emission_ring_inner_radius = scaled_radius * 0.48
	motes.emission_ring_height = 0.06
	motes.emission_ring_axis = Vector3.UP
	motes.one_shot = true
	motes.explosiveness = 0.35
	root.add_child(motes)
	motes.emitting = true

	return root


## Spawns one of 5 unmistakably distinct 3D+shader elemental hit effects (wind, fire, ice, lightning, light).
func spawn_elemental_hit(element_tag: String, world_pos: Vector3) -> void:
	_ensure_resources()
	var elem := _normalize_element(element_tag)
	match elem:
		"fire":
			_spawn_hit_fire(world_pos)
		"ice":
			_spawn_hit_ice(world_pos)
		"lightning":
			_spawn_hit_lightning(world_pos)
		"light":
			_spawn_hit_light(world_pos)
		_:
			_spawn_hit_wind(world_pos)


## Spawns gentle ascending emerald & warm-gold healing light motes + soft floor ripple.
func spawn_heal_motes(world_pos: Vector3) -> void:
	_ensure_resources()
	var root := Node3D.new()
	root.name = "HealMotesVfx"
	add_child(root)
	root.global_position = world_pos
	root.scale = Vector3.ONE * lerpf(1.15, 1.36, clampf((_compute_elemental_scale(world_pos) - 1.32) / maxf(ELEMENTAL_NORMAL_SCALE - 1.32, 0.01), 0.0, 1.0))

	var motes := _create_gpu_burst(
		20, 0.92, Color("#56E390"),
		Vector3(0.0, 1.0, 0.0), 16.0,
		0.95, 1.85, Vector3(0.0, 0.35, 0.0),
		0.045, 0.09, false
	)
	motes.one_shot = true
	motes.explosiveness = 0.25
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	motes.emission_ring_radius = 0.62
	motes.emission_ring_inner_radius = 0.18
	motes.emission_ring_height = 0.12
	motes.emission_ring_axis = Vector3.UP
	root.add_child(motes)
	motes.emitting = true

	var gold_motes := _create_gpu_burst(
		12, 0.85, Color("#FFE47A"),
		Vector3(0.0, 1.0, 0.0), 22.0,
		1.15, 2.05, Vector3(0.0, 0.45, 0.0),
		0.035, 0.07, true
	)
	gold_motes.one_shot = true
	gold_motes.explosiveness = 0.35
	gold_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	gold_motes.emission_ring_radius = 0.56
	gold_motes.emission_ring_inner_radius = 0.14
	gold_motes.emission_ring_height = 0.14
	gold_motes.emission_ring_axis = Vector3.UP
	root.add_child(gold_motes)
	gold_motes.emitting = true

	if _ring_mesh != null:
		for idx in range(2):
			var col := Color("#56E390") if idx == 0 else Color("#FFE47A")
			var rmat := _make_unshaded_mat(col, 1.75, 0.80)
			var ring := MeshInstance3D.new()
			ring.mesh = _ring_mesh
			ring.material_override = rmat
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ring.position.y = 0.05
			ring.scale = Vector3.ONE * 0.30
			root.add_child(ring)

			var rtw := create_tween()
			if idx == 1:
				rtw.tween_interval(0.14)
			rtw.tween_property(ring, "scale", Vector3.ONE * (0.95 + 0.22 * idx), 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			rtw.parallel().tween_property(ring, "position:y", 0.55 + 0.35 * idx, 0.55)
			rtw.parallel().tween_method(func(a: float):
				if is_instance_valid(rmat):
					rmat.set_shader_parameter("u_alpha", a)
			, 0.80, 0.0, 0.55)

	get_tree().create_timer(1.25, true, false, true).timeout.connect(func():
		_recycle_or_free(root)
	)


## Drives MaterialStylizer.set_dissolve 0 -> 1 over duration with upward warm-golden dissolving embers.
func play_monster_dissolve(model_node: Node3D, world_pos: Vector3, duration: float = 0.72) -> void:
	_ensure_resources()
	var dur := maxf(duration, 0.15)
	var edge_col := Color("#FF9E2C")

	var embers := _create_gpu_burst(
		26, dur * 1.15, edge_col.lerp(Color("#FFD166"), 0.35),
		Vector3(0.0, 1.0, 0.0), 32.0,
		0.75, 2.15, Vector3(0.0, 1.35, 0.0),
		0.035, 0.085, true
	)
	embers.one_shot = true
	embers.explosiveness = 0.25
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	embers.emission_box_extents = Vector3(0.45, 0.55, 0.45)
	add_child(embers)
	embers.global_position = world_pos + Vector3(0.0, 0.55, 0.0)
	embers.emitting = true

	get_tree().create_timer(dur + 0.85, true, false, true).timeout.connect(func():
		_release_pooled_burst(embers)
	)

	if model_node == null or not is_instance_valid(model_node):
		await get_tree().create_timer(dur, true, false, true).timeout
		return

	var tw := create_tween()
	tw.tween_method(func(v: float):
		if is_instance_valid(model_node):
			MaterialStylizer.set_dissolve(model_node, v, edge_col)
	, 0.0, 1.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished

	if is_instance_valid(model_node):
		MaterialStylizer.set_dissolve(model_node, 1.0, edge_col)
		model_node.visible = false


## Safe real-clock hitstop with dual SceneTreeTimer(ignore_time_scale=true) + Time.get_ticks_usec() _process watchdog.
## Automatically avoids stomping on external slow-motion (e.g. SkillBannerOverlay's 0.06 Limit Cut-in).
func trigger_hitstop(duration_sec: float = 0.065, min_time_scale: float = 0.05) -> void:
	if not is_inside_tree():
		return
	# Do not override SkillBannerOverlay's active cinematic slow-mo
	if not _hitstop_active and Engine.time_scale < 0.20:
		return

	var dur := clampf(duration_sec, 0.02, 0.16)
	var scl := clampf(min_time_scale, 0.02, 0.25)
	var now_usec := Time.get_ticks_usec()
	var end_usec := now_usec + int(round(dur * 1_000_000.0))

	_hitstop_active = true
	_hitstop_end_usec = maxi(_hitstop_end_usec, end_usec)
	_hitstop_token += 1
	var my_token := _hitstop_token
	Engine.time_scale = scl

	get_tree().create_timer(dur, true, false, true).timeout.connect(func():
		if is_instance_valid(self) and _hitstop_active and _hitstop_token == my_token:
			_restore_hitstop_now()
	)


func _restore_hitstop_now() -> void:
	if not _hitstop_active:
		return
	_hitstop_active = false
	_hitstop_end_usec = 0
	Engine.time_scale = 1.0


## Deterministic multi-element showcase helper (spawns both floor magic circle and elemental hit at world_pos).
func spawn_showcase_element_preview(element_tag: String, world_pos: Vector3) -> Node3D:
	var circle := spawn_magic_circle(world_pos, element_tag, 1.25, 1.15)
	spawn_elemental_hit(element_tag, world_pos)
	return circle


# --- 5 Distinct 3D + Shader Elemental Implementations ---

func _spawn_hit_wind(world_pos: Vector3) -> void:
	var root := Node3D.new()
	root.name = "ElemHit_Wind"
	add_child(root)
	root.global_position = world_pos
	root.scale = Vector3.ONE * _compute_elemental_scale(world_pos)

	var pal: Dictionary = ELEMENT_COLORS["wind"]
	var dur := 0.62

	if _elemental_shader != null and _wind_funnel_mesh != null:
		var fmat := ShaderMaterial.new()
		fmat.shader = _elemental_shader
		fmat.set_shader_parameter("u_mode", 0)
		fmat.set_shader_parameter("u_progress", 0.0)
		fmat.set_shader_parameter("u_color_a", pal["main"])
		fmat.set_shader_parameter("u_color_b", pal["accent"])
		fmat.set_shader_parameter("u_intensity", 1.42)

		var funnel := MeshInstance3D.new()
		funnel.mesh = _wind_funnel_mesh
		funnel.material_override = fmat
		funnel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		funnel.scale = Vector3(0.45, 0.35, 0.45)
		root.add_child(funnel)

		var tw := create_tween()
		tw.tween_property(funnel, "scale", Vector3(1.15, 1.08, 1.15), dur * 0.65).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(funnel, "rotation_degrees:y", 620.0, dur)
		tw.parallel().tween_method(func(t: float):
			if is_instance_valid(fmat):
				fmat.set_shader_parameter("u_progress", t)
		, 0.0, 1.0, dur)

	# 3 curved orbiting wind blades
	if _elemental_shader != null and _wind_blade_mesh != null:
		for i in range(3):
			var bmat := ShaderMaterial.new()
			bmat.shader = _elemental_shader
			bmat.set_shader_parameter("u_mode", 0)
			bmat.set_shader_parameter("u_progress", 0.1)
			bmat.set_shader_parameter("u_color_a", pal["accent"])
			bmat.set_shader_parameter("u_color_b", Color.WHITE)
			bmat.set_shader_parameter("u_intensity", 2.4)

			var pivot := Node3D.new()
			pivot.rotation_degrees.y = float(i) * 120.0
			pivot.position.y = 0.35 + float(i) * 0.30
			root.add_child(pivot)

			var blade := MeshInstance3D.new()
			blade.mesh = _wind_blade_mesh
			blade.material_override = bmat
			blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			blade.position = Vector3(0.75, 0.0, 0.0)
			blade.rotation_degrees = Vector3(18.0, 0.0, 12.0)
			pivot.add_child(blade)

			var btw := create_tween()
			btw.tween_property(pivot, "rotation_degrees:y", float(i) * 120.0 + 480.0, dur)
			btw.parallel().tween_property(pivot, "position:y", pivot.position.y + 1.15, dur)
			btw.parallel().tween_method(func(t: float):
				if is_instance_valid(bmat):
					bmat.set_shader_parameter("u_progress", t)
			, 0.0, 1.0, dur)

	var leaves := _create_gpu_burst(
		18, 0.58, pal["main"],
		Vector3(0.0, 1.0, 0.0), 42.0,
		1.8, 4.2, Vector3(0.0, 1.5, 0.0),
		0.05, 0.10, true
	)
	root.add_child(leaves)
	leaves.emitting = true

	get_tree().create_timer(dur + 0.35, true, false, true).timeout.connect(func():
		_recycle_or_free(root)
	)


func _spawn_hit_fire(world_pos: Vector3) -> void:
	var root := Node3D.new()
	root.name = "ElemHit_Fire"
	add_child(root)
	root.global_position = world_pos
	root.scale = Vector3.ONE * _compute_elemental_scale(world_pos)

	var pal: Dictionary = ELEMENT_COLORS["fire"]
	var dur := 0.64

	if _elemental_shader != null and _fire_pillar_mesh != null:
		# Outer crimson-orange flame pillar
		var omat := ShaderMaterial.new()
		omat.shader = _elemental_shader
		omat.set_shader_parameter("u_mode", 1)
		omat.set_shader_parameter("u_progress", 0.0)
		omat.set_shader_parameter("u_color_a", pal["main"])
		omat.set_shader_parameter("u_color_b", pal["accent"])
		omat.set_shader_parameter("u_intensity", 2.4)

		var pillar := MeshInstance3D.new()
		pillar.mesh = _fire_pillar_mesh
		pillar.material_override = omat
		pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pillar.scale = Vector3(0.45, 0.18, 0.45)
		root.add_child(pillar)

		# Bright inner amber core
		var imat := ShaderMaterial.new()
		imat.shader = _elemental_shader
		imat.set_shader_parameter("u_mode", 1)
		imat.set_shader_parameter("u_progress", 0.0)
		imat.set_shader_parameter("u_color_a", pal["accent"])
		imat.set_shader_parameter("u_color_b", Color("#FFF3C4"))
		imat.set_shader_parameter("u_intensity", 2.8)

		var core := MeshInstance3D.new()
		core.mesh = _fire_pillar_mesh
		core.material_override = imat
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		core.scale = Vector3(0.25, 0.14, 0.25)
		root.add_child(core)

		var tw := create_tween()
		tw.tween_property(pillar, "scale", Vector3(1.12, 1.15, 1.12), 0.20).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(core, "scale", Vector3(0.65, 0.92, 0.65), 0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(pillar, "rotation_degrees:y", 140.0, dur)
		tw.parallel().tween_method(func(t: float):
			if is_instance_valid(omat):
				omat.set_shader_parameter("u_progress", t)
			if is_instance_valid(imat):
				imat.set_shader_parameter("u_progress", t)
		, 0.0, 1.0, dur)

	# Expanding ground scorch / fire ring
	if _ring_mesh != null:
		var rmat := _make_unshaded_mat(pal["main"].lerp(pal["accent"], 0.35), 2.3, 0.92)
		var ring := MeshInstance3D.new()
		ring.mesh = _ring_mesh
		ring.material_override = rmat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.position.y = 0.06
		ring.scale = Vector3.ONE * 0.25
		root.add_child(ring)

		var rtw := create_tween()
		rtw.tween_property(ring, "scale", Vector3.ONE * 1.80, 0.38).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		rtw.parallel().tween_method(func(a: float):
			if is_instance_valid(rmat):
				rmat.set_shader_parameter("u_alpha", a)
		, 0.92, 0.0, 0.44)

	var embers := _create_gpu_burst(
		22, 0.68, pal["accent"],
		Vector3(0.0, 1.0, 0.0), 48.0,
		2.2, 5.2, Vector3(0.0, 1.8, 0.0),
		0.045, 0.10, true
	)
	root.add_child(embers)
	embers.emitting = true

	get_tree().create_timer(dur + 0.40, true, false, true).timeout.connect(func():
		_recycle_or_free(root)
	)


func _spawn_hit_ice(world_pos: Vector3) -> void:
	var root := Node3D.new()
	root.name = "ElemHit_Ice"
	add_child(root)
	root.global_position = world_pos
	root.scale = Vector3.ONE * _compute_elemental_scale(world_pos)

	var pal: Dictionary = ELEMENT_COLORS["ice"]
	var dur := 0.72

	if _elemental_shader != null and _ice_crystal_mesh != null:
		var cmat := ShaderMaterial.new()
		cmat.shader = _elemental_shader
		cmat.set_shader_parameter("u_mode", 2)
		cmat.set_shader_parameter("u_progress", 0.0)
		cmat.set_shader_parameter("u_color_a", pal["main"])
		cmat.set_shader_parameter("u_color_b", pal["accent"])
		cmat.set_shader_parameter("u_intensity", 1.95)

		# 7 angled translucent crystal prisms bursting outward from ground
		var spire_count := 7
		for i in range(spire_count):
			var ang := float(i) * TAU / float(spire_count) + _rng.randf_range(-0.18, 0.18)
			var dist := 0.15 if i == 0 else _rng.randf_range(0.32, 0.68)
			var tilt := 6.0 if i == 0 else _rng.randf_range(22.0, 44.0)
			var target_s := Vector3(1.15, 1.38, 1.15) if i == 0 else Vector3.ONE * _rng.randf_range(0.78, 1.15)

			var spire := MeshInstance3D.new()
			spire.mesh = _ice_crystal_mesh
			spire.material_override = cmat
			spire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			spire.position = Vector3(cos(ang) * dist, -0.10, sin(ang) * dist)
			spire.rotation_degrees = Vector3(sin(ang) * tilt, -rad_to_deg(ang), -cos(ang) * tilt)
			spire.scale = Vector3(target_s.x, 0.05, target_s.z)
			root.add_child(spire)

			var stw := create_tween()
			if i > 0:
				stw.tween_interval(float(i % 3) * 0.028)
			stw.tween_property(spire, "scale", target_s, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

		var ptw := create_tween()
		ptw.tween_method(func(t: float):
			if is_instance_valid(cmat):
				cmat.set_shader_parameter("u_progress", t)
		, 0.0, 1.0, dur)

	# Frost ground ring
	if _ring_mesh != null:
		var rmat := _make_unshaded_mat(pal["accent"], 1.85, 0.85)
		var ring := MeshInstance3D.new()
		ring.mesh = _ring_mesh
		ring.material_override = rmat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.position.y = 0.05
		ring.scale = Vector3.ONE * 0.25
		root.add_child(ring)

		var rtw := create_tween()
		rtw.tween_property(ring, "scale", Vector3.ONE * 1.48, 0.26).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		rtw.parallel().tween_method(func(a: float):
			if is_instance_valid(rmat):
				rmat.set_shader_parameter("u_alpha", a)
		, 0.85, 0.0, 0.45)

	var shards := _create_gpu_burst(
		16, 0.56, pal["accent"],
		Vector3(0.0, 1.0, 0.0), 85.0,
		1.8, 4.4, Vector3(0.0, -3.5, 0.0),
		0.045, 0.095, true
	)
	root.add_child(shards)
	shards.emitting = true

	get_tree().create_timer(dur + 0.35, true, false, true).timeout.connect(func():
		_recycle_or_free(root)
	)


func _spawn_hit_lightning(world_pos: Vector3) -> void:
	var root := Node3D.new()
	root.name = "ElemHit_Lightning"
	add_child(root)
	root.global_position = world_pos
	root.scale = Vector3.ONE * _compute_elemental_scale(world_pos)

	var pal: Dictionary = ELEMENT_COLORS["lightning"]
	var dur := 0.46

	if _elemental_shader != null:
		var lmat := ShaderMaterial.new()
		lmat.shader = _elemental_shader
		lmat.set_shader_parameter("u_mode", 3)
		lmat.set_shader_parameter("u_progress", 0.0)
		lmat.set_shader_parameter("u_color_a", pal["main"])
		lmat.set_shader_parameter("u_color_b", pal["accent"])
		lmat.set_shader_parameter("u_intensity", 3.1)

		var bolt_mesh := _create_lightning_bolt_mesh(6.2, 0.22)
		var bolt := MeshInstance3D.new()
		bolt.mesh = bolt_mesh
		bolt.material_override = lmat
		bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(bolt)

		var tw := create_tween()
		tw.tween_method(func(t: float):
			if is_instance_valid(lmat):
				lmat.set_shader_parameter("u_progress", t)
		, 0.0, 1.0, dur)

	# Expanding electric ground arc ring
	if _ring_mesh != null:
		var rmat := _make_unshaded_mat(pal["accent"], 2.4, 0.94)
		var ring := MeshInstance3D.new()
		ring.mesh = _ring_mesh
		ring.material_override = rmat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.position.y = 0.07
		ring.scale = Vector3.ONE * 0.22
		root.add_child(ring)

		var rtw := create_tween()
		rtw.tween_property(ring, "scale", Vector3.ONE * 1.68, 0.24).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		rtw.parallel().tween_method(func(a: float):
			if is_instance_valid(rmat):
				rmat.set_shader_parameter("u_alpha", a)
		, 0.94, 0.0, 0.34)

	var sparks := _create_gpu_burst(
		18, 0.38, pal["accent"],
		Vector3(0.0, 0.85, 0.0), 140.0,
		3.2, 7.2, Vector3(0.0, -5.0, 0.0),
		0.04, 0.09, true
	)
	root.add_child(sparks)
	sparks.emitting = true

	get_tree().create_timer(dur + 0.35, true, false, true).timeout.connect(func():
		_recycle_or_free(root)
	)


func _spawn_hit_light(world_pos: Vector3) -> void:
	var root := Node3D.new()
	root.name = "ElemHit_Light"
	add_child(root)
	root.global_position = world_pos
	root.scale = Vector3.ONE * _compute_elemental_scale(world_pos)

	var pal: Dictionary = ELEMENT_COLORS["light"]
	var dur := 0.72

	if _elemental_shader != null and _light_column_mesh != null:
		var lmat := ShaderMaterial.new()
		lmat.shader = _elemental_shader
		lmat.set_shader_parameter("u_mode", 4)
		lmat.set_shader_parameter("u_progress", 0.0)
		lmat.set_shader_parameter("u_color_a", pal["main"])
		lmat.set_shader_parameter("u_color_b", pal["accent"])
		lmat.set_shader_parameter("u_intensity", 1.22)

		var col_mi := MeshInstance3D.new()
		col_mi.mesh = _light_column_mesh
		col_mi.material_override = lmat
		col_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		col_mi.scale = Vector3(0.35, 1.0, 0.35)
		root.add_child(col_mi)

		var tw := create_tween()
		tw.tween_property(col_mi, "scale", Vector3(1.12, 1.0, 1.12), 0.24).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(col_mi, "rotation_degrees:y", 160.0, dur)
		tw.parallel().tween_method(func(t: float):
			if is_instance_valid(lmat):
				lmat.set_shader_parameter("u_progress", t)
		, 0.0, 1.0, dur)

	# Rotating 8-point starburst positioned gracefully as an upper radiant halo so character face stays clear & fits 1.42x view
	if _starburst_mesh != null:
		var smat := _make_unshaded_mat(pal["main"].lerp(pal["accent"], 0.45), 1.32, 0.56)
		var star := MeshInstance3D.new()
		star.mesh = _starburst_mesh
		star.material_override = smat
		star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		star.position = Vector3(0.0, 1.92, 0.0)
		star.scale = Vector3.ONE * 0.20
		root.add_child(star)

		var stw := create_tween()
		stw.tween_property(star, "scale", Vector3.ONE * 0.72, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		stw.parallel().tween_property(star, "rotation_degrees:y", 220.0, dur)
		stw.parallel().tween_property(star, "rotation_degrees:z", 65.0, dur)
		stw.parallel().tween_method(func(a: float):
			if is_instance_valid(smat):
				smat.set_shader_parameter("u_alpha", a)
		, 0.56, 0.0, dur)

	var motes := _create_gpu_burst(
		20, 0.72, pal["accent"],
		Vector3(0.0, 1.0, 0.0), 34.0,
		1.4, 3.4, Vector3(0.0, 1.1, 0.0),
		0.04, 0.085, true
	)
	root.add_child(motes)
	motes.emitting = true

	get_tree().create_timer(dur + 0.35, true, false, true).timeout.connect(func():
		_recycle_or_free(root)
	)


# --- Shared Procedural Mesh & Material Builders ---

func _ensure_resources() -> void:
	if _resources_ready:
		return
	_resources_ready = true

	if ResourceLoader.exists(SLASH_SHADER_PATH):
		_slash_shader = ResourceLoader.load(SLASH_SHADER_PATH) as Shader
	if ResourceLoader.exists(MAGIC_CIRCLE_SHADER_PATH):
		_circle_shader = ResourceLoader.load(MAGIC_CIRCLE_SHADER_PATH) as Shader
	if ResourceLoader.exists(ELEMENTAL_SHADER_PATH):
		_elemental_shader = ResourceLoader.load(ELEMENTAL_SHADER_PATH) as Shader
	if ResourceLoader.exists(TOON_SHADER_PATH):
		_toon_shader = ResourceLoader.load(TOON_SHADER_PATH) as Shader
	if ResourceLoader.exists(OUTLINE_SHADER_PATH):
		_outline_shader = ResourceLoader.load(OUTLINE_SHADER_PATH) as Shader
	if _unshaded_vfx_shader == null:
		_unshaded_vfx_shader = Shader.new()
		_unshaded_vfx_shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, fog_disabled;
uniform vec3 u_rgb = vec3(1.0);
uniform float u_alpha = 1.0;
void fragment() {
	ALBEDO = u_rgb;
	ALPHA = u_alpha;
}
"""

	_slash_ribbon_mesh = _build_slash_ribbon_mesh()
	_circle_quad_mesh = _build_floor_quad_mesh()
	_ring_mesh = _build_ring_mesh(0.68, 1.0, 28)
	_wind_funnel_mesh = _build_funnel_mesh(0.32, 1.32, 2.35, 24, 5)
	_wind_blade_mesh = _build_wind_blade_mesh()
	_fire_pillar_mesh = _build_flame_pillar_mesh()
	_ice_crystal_mesh = _build_ice_crystal_mesh()
	_light_column_mesh = _build_funnel_mesh(0.86, 0.56, 4.6, 20, 4)
	_starburst_mesh = _build_starburst_mesh()
	_particle_diamond_mesh = _build_diamond_mesh()

	_particle_sphere_mesh = SphereMesh.new()
	_particle_sphere_mesh.radius = 0.5
	_particle_sphere_mesh.height = 1.0
	_particle_sphere_mesh.radial_segments = 6
	_particle_sphere_mesh.rings = 3

	for _i in range(16):
		var bp := CPUParticles3D.new()
		bp.one_shot = true
		bp.local_coords = true
		bp.explosiveness = 0.94
		bp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bp.mesh = _particle_diamond_mesh
		bp.material_override = _make_unshaded_mat(Color.WHITE, 1.85, 0.94)
		_burst_pool.append(bp)


func _normalize_element(tag: String) -> String:
	var t := tag.strip_edges().to_lower()
	if t == "earth":
		return "fire"
	if ELEMENT_COLORS.has(t):
		return t
	return "wind"


func _make_unshaded_mat(col: Color, energy: float = 1.6, alpha: float = 1.0) -> ShaderMaterial:
	_ensure_resources()
	var mat := ShaderMaterial.new()
	mat.shader = _unshaded_vfx_shader
	mat.set_shader_parameter("u_rgb", Vector3(col.r * energy, col.g * energy, col.b * energy))
	mat.set_shader_parameter("u_alpha", alpha)
	return mat


func _recycle_or_free(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	var children := node.get_children()
	for ch in children:
		if ch is CPUParticles3D:
			var cp := ch as CPUParticles3D
			if _burst_pool.has(cp):
				cp.emitting = false
				cp.position = Vector3.ZERO
				cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINT
				node.remove_child(cp)
	node.queue_free()


func _release_pooled_burst(cp: CPUParticles3D) -> void:
	if cp == null or not is_instance_valid(cp):
		return
	cp.emitting = false
	cp.position = Vector3.ZERO
	cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINT
	var par := cp.get_parent()
	if par != null:
		par.remove_child(cp)
	if not _burst_pool.has(cp):
		cp.queue_free()


func _create_gpu_burst(
	amount: int, lifetime: float, col: Color, dir: Vector3, spread_deg: float,
	vel_min: float, vel_max: float, gravity_v: Vector3,
	scl_min: float, scl_max: float, use_diamond: bool
) -> CPUParticles3D:
	var p: CPUParticles3D = null
	for cand in _burst_pool:
		if cand != null and is_instance_valid(cand) and cand.get_parent() == null and not cand.emitting:
			p = cand
			break
	if p == null:
		p = CPUParticles3D.new()
		p.one_shot = true
		p.local_coords = true
		p.explosiveness = 0.94
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.material_override = _make_unshaded_mat(col, 1.85, 0.94)
		_burst_pool.append(p)

	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINT
	p.position = Vector3.ZERO
	p.amount = amount
	p.lifetime = lifetime
	p.one_shot = true
	p.local_coords = true
	p.explosiveness = 0.94
	p.direction = dir
	p.spread = spread_deg
	p.initial_velocity_min = vel_min
	p.initial_velocity_max = vel_max
	p.gravity = gravity_v
	p.scale_amount_min = scl_min
	p.scale_amount_max = scl_max
	p.color = Color.WHITE

	var mesh: Mesh = _particle_diamond_mesh if (use_diamond and _particle_diamond_mesh != null) else _particle_sphere_mesh
	if p.mesh != mesh:
		p.mesh = mesh
	if p.material_override is ShaderMaterial:
		var sm := p.material_override as ShaderMaterial
		sm.set_shader_parameter("u_rgb", Vector3(col.r * 1.85, col.g * 1.85, col.b * 1.85))
		sm.set_shader_parameter("u_alpha", 0.94)
	else:
		p.material_override = _make_unshaded_mat(col, 1.85, 0.94)
	p.restart()
	return p


func _build_slash_ribbon_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 24
	var start_a := deg_to_rad(-82.0)
	var end_a := deg_to_rad(82.0)
	for i in range(segs):
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var a0 := lerpf(start_a, end_a, t0)
		var a1 := lerpf(start_a, end_a, t1)

		var w0 := 0.52 + 0.48 * sin(t0 * PI)
		var w1 := 0.52 + 0.48 * sin(t1 * PI)
		var r_out := 1.0
		var r_in0 := 1.0 - 0.44 * w0
		var r_in1 := 1.0 - 0.44 * w1

		var in0 := Vector3(sin(a0) * r_in0, 0.0, -cos(a0) * r_in0)
		var out0 := Vector3(sin(a0) * r_out, 0.0, -cos(a0) * r_out)
		var in1 := Vector3(sin(a1) * r_in1, 0.0, -cos(a1) * r_in1)
		var out1 := Vector3(sin(a1) * r_out, 0.0, -cos(a1) * r_out)

		_push_quad_uv(st, in0, out0, out1, in1, Vector2(t0, 0.0), Vector2(t0, 1.0), Vector2(t1, 1.0), Vector2(t1, 0.0), Vector3.UP)
	return st.commit()


func _build_floor_quad_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_push_quad_uv(
		st,
		Vector3(-1.0, 0.0, -1.0), Vector3(1.0, 0.0, -1.0),
		Vector3(1.0, 0.0, 1.0), Vector3(-1.0, 0.0, 1.0),
		Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0),
		Vector3.UP
	)
	return st.commit()


func _build_ring_mesh(r_in: float, r_out: float, segs: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segs):
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var a0 := t0 * TAU
		var a1 := t1 * TAU
		var p0 := Vector3(cos(a0) * r_in, 0.0, sin(a0) * r_in)
		var p1 := Vector3(cos(a0) * r_out, 0.0, sin(a0) * r_out)
		var p2 := Vector3(cos(a1) * r_out, 0.0, sin(a1) * r_out)
		var p3 := Vector3(cos(a1) * r_in, 0.0, sin(a1) * r_in)
		_push_quad_uv(st, p0, p1, p2, p3, Vector2(t0, 0.0), Vector2(t0, 1.0), Vector2(t1, 1.0), Vector2(t1, 0.0), Vector3.UP)
	return st.commit()


func _build_funnel_mesh(r_bot: float, r_top: float, height: float, rad_segs: int, y_segs: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iy in range(y_segs):
		var v0 := float(iy) / float(y_segs)
		var v1 := float(iy + 1) / float(y_segs)
		var r0 := lerpf(r_bot, r_top, pow(v0, 1.15))
		var r1 := lerpf(r_bot, r_top, pow(v1, 1.15))
		var y0 := v0 * height
		var y1 := v1 * height
		for ix in range(rad_segs):
			var u0 := float(ix) / float(rad_segs)
			var u1 := float(ix + 1) / float(rad_segs)
			var a0 := u0 * TAU
			var a1 := u1 * TAU
			var p00 := Vector3(cos(a0) * r0, y0, sin(a0) * r0)
			var p10 := Vector3(cos(a1) * r0, y0, sin(a1) * r0)
			var p11 := Vector3(cos(a1) * r1, y1, sin(a1) * r1)
			var p01 := Vector3(cos(a0) * r1, y1, sin(a0) * r1)
			var n := Vector3(cos((a0 + a1) * 0.5), 0.25, sin((a0 + a1) * 0.5)).normalized()
			_push_quad_uv(st, p00, p10, p11, p01, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1), n)
	return st.commit()


func _build_wind_blade_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 10
	for i in range(segs):
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var a0 := (t0 - 0.5) * 1.4
		var a1 := (t1 - 0.5) * 1.4
		var w0 := 0.16 * sin(t0 * PI)
		var w1 := 0.16 * sin(t1 * PI)
		var p0 := Vector3(cos(a0) * 0.55 - 0.55, -w0, sin(a0) * 0.72)
		var p1 := Vector3(cos(a0) * 0.55 - 0.55, w0, sin(a0) * 0.72)
		var p2 := Vector3(cos(a1) * 0.55 - 0.55, w1, sin(a1) * 0.72)
		var p3 := Vector3(cos(a1) * 0.55 - 0.55, -w1, sin(a1) * 0.72)
		_push_quad_uv(st, p0, p1, p2, p3, Vector2(t0, 0.0), Vector2(t0, 1.0), Vector2(t1, 1.0), Vector2(t1, 0.0), Vector3.RIGHT)
	return st.commit()


func _build_flame_pillar_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rad_segs := 20
	var y_segs := 6
	var height := 2.45
	for iy in range(y_segs):
		var v0 := float(iy) / float(y_segs)
		var v1 := float(iy + 1) / float(y_segs)
		var r0 := 0.68 - 0.20 * sin(v0 * PI * 0.75) + 0.24 * v0 * v0
		var r1 := 0.68 - 0.20 * sin(v1 * PI * 0.75) + 0.24 * v1 * v1
		var y0 := v0 * height
		var y1 := v1 * height
		for ix in range(rad_segs):
			var u0 := float(ix) / float(rad_segs)
			var u1 := float(ix + 1) / float(rad_segs)
			var a0 := u0 * TAU
			var a1 := u1 * TAU
			var p00 := Vector3(cos(a0) * r0, y0, sin(a0) * r0)
			var p10 := Vector3(cos(a1) * r0, y0, sin(a1) * r0)
			var p11 := Vector3(cos(a1) * r1, y1, sin(a1) * r1)
			var p01 := Vector3(cos(a0) * r1, y1, sin(a0) * r1)
			var n := Vector3(cos((a0 + a1) * 0.5), 0.1, sin((a0 + a1) * 0.5)).normalized()
			_push_quad_uv(st, p00, p10, p11, p01, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1), n)
	return st.commit()


func _build_ice_crystal_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 6
	var r_bot := 0.14
	var r_mid := 0.21
	var h_mid := 0.85
	var h_tip := 1.32
	var tip := Vector3(0.0, h_tip, 0.0)
	var bot_c := Vector3(0.0, 0.0, 0.0)
	for i in range(sides):
		var u0 := float(i) / float(sides)
		var u1 := float(i + 1) / float(sides)
		var a0 := u0 * TAU
		var a1 := u1 * TAU
		var b0 := Vector3(cos(a0) * r_bot, 0.0, sin(a0) * r_bot)
		var b1 := Vector3(cos(a1) * r_bot, 0.0, sin(a1) * r_bot)
		var m0 := Vector3(cos(a0) * r_mid, h_mid, sin(a0) * r_mid)
		var m1 := Vector3(cos(a1) * r_mid, h_mid, sin(a1) * r_mid)

		var side_n := ((m1 - b0).cross(m0 - b0)).normalized()
		if side_n.dot(Vector3(cos((a0 + a1) * 0.5), 0.0, sin((a0 + a1) * 0.5))) < 0.0:
			side_n = -side_n
		_push_quad_uv(st, b0, b1, m1, m0, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 0.7), Vector2(u0, 0.7), side_n)

		var cap_n := ((tip - m0).cross(m1 - m0)).normalized()
		if cap_n.y < 0.0:
			cap_n = -cap_n
		_push_tri_uv(st, m0, m1, tip, Vector2(u0, 0.7), Vector2(u1, 0.7), Vector2((u0 + u1) * 0.5, 1.0), cap_n)
		_push_tri_uv(st, b1, b0, bot_c, Vector2(u1, 0.0), Vector2(u0, 0.0), Vector2(0.5, 0.0), Vector3.DOWN)
	return st.commit()


func _create_lightning_bolt_mesh(height: float, base_width: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Main jagged trunk from sky -> target
	var trunk_pts: Array[Vector3] = []
	var segs := 8
	for i in range(segs + 1):
		var t := float(i) / float(segs)
		var y := lerpf(height, 0.12, t)
		var jitter_r := 0.0 if (i == 0 or i == segs) else _rng.randf_range(0.18, 0.48)
		var ang := _rng.randf_range(0.0, TAU)
		var ox := cos(ang) * jitter_r + (1.0 - t) * 0.35
		var oz := sin(ang) * jitter_r
		trunk_pts.append(Vector3(ox, y, oz))
	_append_ribbon_polyline(st, trunk_pts, base_width)

	# 2 jagged fork branches
	for b_idx in range(2):
		var start_i := 2 + b_idx * 2
		var p0 := trunk_pts[start_i]
		var branch_dir := Vector3(_rng.randf_range(-0.9, 0.9), -0.85, _rng.randf_range(-0.7, 0.7)).normalized()
		var fork_pts: Array[Vector3] = [p0]
		for k in range(1, 4):
			var ft := float(k) / 3.0
			var j := Vector3(_rng.randf_range(-0.22, 0.22), 0.0, _rng.randf_range(-0.22, 0.22))
			fork_pts.append(p0 + branch_dir * (ft * 1.95) + j)
		_append_ribbon_polyline(st, fork_pts, base_width * 0.52)

	return st.commit()


func _append_ribbon_polyline(st: SurfaceTool, pts: Array[Vector3], half_w: float) -> void:
	if pts.size() < 2:
		return
	var axes: Array[Vector3] = [Vector3.RIGHT, Vector3.FORWARD]
	for ax in axes:
		for i in range(pts.size() - 1):
			var v0 := float(i) / float(pts.size() - 1)
			var v1 := float(i + 1) / float(pts.size() - 1)
			var p0 := pts[i]
			var p1 := pts[i + 1]
			var dir := (p1 - p0).normalized()
			var side := dir.cross(ax)
			if side.length_squared() < 0.01:
				side = dir.cross(Vector3.UP)
			side = side.normalized() * half_w
			var n: Vector3 = ax
			_push_quad_uv(
				st,
				p0 - side, p0 + side, p1 + side, p1 - side,
				Vector2(0.0, v0), Vector2(1.0, v0), Vector2(1.0, v1), Vector2(0.0, v1),
				n
			)


func _build_starburst_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(4):
		var a := float(i) * PI * 0.25
		var dir := Vector3(cos(a), sin(a), 0.0)
		var perp := Vector3(-sin(a), cos(a), 0.0) * 0.14
		var ray_len := 1.15 if (i % 2 == 0) else 0.78
		var tip_a := dir * ray_len
		var tip_b := -dir * ray_len
		var z_off := Vector3(0.0, 0.0, 0.04 * float(i % 2))
		_push_tri_uv(st, -perp + z_off, perp + z_off, tip_a + z_off, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(0.5, 1.0), Vector3.FORWARD)
		_push_tri_uv(st, perp + z_off, -perp + z_off, tip_b + z_off, Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(0.5, 1.0), Vector3.FORWARD)
		# Orthogonal crossed plane so starburst shines cleanly in 3D
		var perp_z := Vector3(0.0, 0.0, 0.14)
		_push_tri_uv(st, -perp_z, perp_z, tip_a, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(0.5, 1.0), Vector3.UP)
		_push_tri_uv(st, perp_z, -perp_z, tip_b, Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(0.5, 1.0), Vector3.UP)
	return st.commit()


func _build_diamond_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(0.0, 0.75, 0.0)
	var bot := Vector3(0.0, -0.75, 0.0)
	var ring: Array[Vector3] = [
		Vector3(0.32, 0.0, 0.0),
		Vector3(0.0, 0.0, 0.32),
		Vector3(-0.32, 0.0, 0.0),
		Vector3(0.0, 0.0, -0.32),
	]
	for i in range(4):
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % 4]
		var n_top: Vector3 = ((b - a).cross(top - a)).normalized()
		var n_bot: Vector3 = ((a - b).cross(bot - b)).normalized()
		_push_tri_uv(st, a, b, top, Vector2(0, 0), Vector2(1, 0), Vector2(0.5, 1), n_top)
		_push_tri_uv(st, b, a, bot, Vector2(1, 0), Vector2(0, 0), Vector2(0.5, 1), n_bot)
	return st.commit()


func _push_quad_uv(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2, n: Vector3) -> void:
	_push_tri_uv(st, a, b, c, ua, ub, uc, n)
	_push_tri_uv(st, a, c, d, ua, uc, ud, n)


func _push_tri_uv(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, n: Vector3) -> void:
	st.set_normal(n)
	st.set_uv(ua)
	st.add_vertex(a)
	st.set_normal(n)
	st.set_uv(ub)
	st.add_vertex(b)
	st.set_normal(n)
	st.set_uv(uc)
	st.add_vertex(c)
