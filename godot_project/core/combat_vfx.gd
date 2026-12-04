extends Node3D
class_name CombatVfx

## Shader-Driven Combat VFX, Pooled GPUParticles3D, Dynamic Skill OmniLights,
## Ground Scorch Decals & Minimalist Translucent Ground Projections (flattened from R35..R36).
## - Zero per-frame mesh, material, or scene-tree allocations after `setup()`.
## - `cast_shadow = SHADOW_CASTING_SETTING_OFF` and `gi_mode = GI_MODE_DISABLED`
##   on every MeshInstance3D so static scene batching & light bakes are untouched.
## - All generated ArrayMeshes guarantee `ARRAY_NORMAL` + `ARRAY_TEX_UV`.

const _VfxMeshes := preload("res://core/combat_vfx_meshes.gd")

const ARC_SEGMENTS: int = 18
const BURST_POOL_SIZE: int = 8
const CANCEL_RING_POOL_SIZE: int = 4
const HEAL_POOL_SIZE: int = 4
const SLASH_POOL_SIZE: int = 8
const PIERCE_POOL_SIZE: int = 6
const THUNDER_BOLT_POOL_SIZE: int = 4
const NOVA_POOL_SIZE: int = 6
const TAUNT_POOL_SIZE: int = 3
const BUFF_POOL_SIZE: int = 4
const GUARD_POOL_SIZE: int = 4

const NOVA_PILLAR_COUNT: int = 8
const SPARK_COUNT: int = 3
const BUFF_PRISM_COUNT: int = 4

const SHADER_SLASH_ARC_PATH: String = "res://shaders/round36_battle_cinema/r36_vfx_slash_arc.gdshader"
const SHADER_ENERGY_NOVA_PATH: String = "res://shaders/round36_battle_cinema/r36_vfx_energy_nova.gdshader"
const SHADER_GROUND_RUNE_PATH: String = "res://shaders/round36_battle_cinema/r36_vfx_ground_rune.gdshader"
const SHADER_TETHER_STREAM_PATH: String = "res://shaders/round36_battle_cinema/r36_vfx_tether_stream.gdshader"
const SCORCH_DECAL_TEX_PATH: String = "res://assets/round36_battle_cinema/textures/r36_scorch_crater_decal.png"

const LIGHT_POOL_SIZE: int = 3
const SCORCH_POOL_SIZE: int = 6
const CAST_ARC_POOL_SIZE: int = 8
const PARTICLE_SLOTS_PER_TYPE: int = 2

var _meshes: RefCounted = _VfxMeshes.new()
var _initialized: bool = false
var _clock: float = 0.0

# Diagnostic counters populated during _build_all_pools()
var _total_pooled_nodes: int = 0
var _total_mesh_instances: int = 0
var _total_materials: int = 0
var _custom_shader_material_count: int = 0
var _cinema_clean_ground: bool = false

# Loaded shaders & decal texture
var _sh_slash: Shader = null
var _sh_nova: Shader = null
var _sh_ground: Shader = null
var _sh_tether: Shader = null
var _scorch_decal_tex: Texture2D = null

# Continuous-UV shared geometry assets
var _uv_ground_quad: PlaneMesh = null
var _uv_slash_narrow: ArrayMesh = null
var _uv_slash_med: ArrayMesh = null
var _uv_slash_wide: ArrayMesh = null
var _uv_vortex_funnel: ArrayMesh = null
var _uv_ribbon_ring: ArrayMesh = null
var _uv_beam_cyl: ArrayMesh = null
var _uv_dome_shield: ArrayMesh = null
var _uv_hex_barrier: ArrayMesh = null
var _uv_lance_beam: ArrayMesh = null
var _uv_tether_ribbon: ArrayMesh = null
var _uv_cast_arc_ribbon: ArrayMesh = null
var _uv_target_arrow: ArrayMesh = null
var _uv_parry_cross_star: ArrayMesh = null
var _uv_spiral_ribbons: ArrayMesh = null
var _uv_prayer_ribbons: ArrayMesh = null

# Persistent positional / warning nodes & shader materials
var _target_ring_root: Node3D = null
var _target_quad_mat: ShaderMaterial = null
var _target_overhead_arrow: MeshInstance3D = null
var _target_overhead_mat: StandardMaterial3D = null

var _aggro_ring_root: Node3D = null
var _aggro_ring_inner: MeshInstance3D = null
var _aggro_quad_mat: ShaderMaterial = null
var _aggro_tether_mesh: MeshInstance3D = null
var _tether_stream_mat: ShaderMaterial = null

var _telegraph_root: Node3D = null
var _telegraph_border_mesh: MeshInstance3D = null
var _telegraph_quad_mat: ShaderMaterial = null

var _enemy_guard_root: Node3D = null
var _guard_barrier_mat: ShaderMaterial = null
var _guard_ground_mat: ShaderMaterial = null

var _enemy_windup_root: Node3D = null
var _windup_ground_mat: ShaderMaterial = null
var _windup_halo_mat: ShaderMaterial = null
var _windup_halo_mi: MeshInstance3D = null

# Pooled effect slots
var _burst_pool: Array[Dictionary] = []
var _burst_cursor: int = 0
var _cancel_pool: Array[Dictionary] = []
var _cancel_cursor: int = 0
var _heal_pool: Array[Dictionary] = []
var _heal_cursor: int = 0
var _slash_pool: Array[Dictionary] = []
var _slash_cursor: int = 0
var _pierce_pool: Array[Dictionary] = []
var _pierce_cursor: int = 0
var _thunder_bolt_pool: Array[Dictionary] = []
var _thunder_bolt_cursor: int = 0
var _nova_pool: Array[Dictionary] = []
var _nova_cursor: int = 0
var _taunt_pool: Array[Dictionary] = []
var _taunt_cursor: int = 0
var _buff_pool: Array[Dictionary] = []
var _buff_cursor: int = 0
var _guard_pool: Array[Dictionary] = []
var _guard_cursor: int = 0

var _light_pool: Array[Dictionary] = []
var _light_cursor: int = 0
var _scorch_pool: Array[Dictionary] = []
var _scorch_cursor: int = 0
var _cast_arc_pool: Array[Dictionary] = []
var _cast_arc_cursor: int = 0
var _gpu_particle_pool: Array[Dictionary] = []
var _gpu_type_cursors: Dictionary = {"spark": 0, "petal": 0, "dust": 0, "star": 0}
var _particle_textures: Dictionary = {}


func setup(root: Node3D) -> void:
	if root != null and is_instance_valid(root) and get_parent() != root:
		if get_parent() != null:
			get_parent().remove_child(self)
		root.add_child(self)
	if not _initialized:
		_build_all_pools()
		_initialized = true
	clear_all()


func _ensure_init() -> void:
	if not _initialized:
		_build_all_pools()
		_initialized = true


func _make_unshaded_mat(col: Color, additive: bool = false, priority: int = 2) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	mat.albedo_color = col
	mat.render_priority = priority
	_total_materials += 1
	return mat


func _make_vfx_shader_mat(sh: Shader, priority: int = 4) -> Material:
	if sh != null:
		var sm: ShaderMaterial = ShaderMaterial.new()
		sm.shader = sh
		sm.render_priority = priority
		_total_materials += 1
		_custom_shader_material_count += 1
		return sm
	return _make_unshaded_mat(Color.WHITE, false, priority)


func _make_mesh_inst(mesh: Mesh, mat: Material, node_name: String) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_total_mesh_instances += 1
	_total_pooled_nodes += 1
	return mi


func _make_pool_root(node_name: String, parent: Node3D = null) -> Node3D:
	var n: Node3D = Node3D.new()
	n.name = node_name
	if parent != null:
		parent.add_child(n)
	else:
		add_child(n)
	_total_pooled_nodes += 1
	return n


func _contrast_base_color(col: Color, alpha: float = 0.90) -> Color:
	var sat: float = clampf(col.s * 1.18 + 0.16, 0.25, 1.0) if col.s >= 0.08 else col.s
	var val: float = clampf(col.v * 0.66, 0.36, 0.78)
	return Color.from_hsv(col.h, sat, val, clampf(alpha, 0.0, 1.0))


func _bright_core_color(col: Color, white_mix: float = 0.52, alpha: float = 0.96) -> Color:
	var lit: Color = col.lerp(Color(1.0, 0.99, 0.95, 1.0), clampf(white_mix, 0.0, 1.0))
	lit.a = clampf(alpha, 0.0, 1.0)
	return lit


func _set_vfx_pos(n: Node3D, p: Vector3) -> void:
	if n == null:
		return
	if n.is_inside_tree():
		n.global_position = p
	else:
		n.position = p


func _orient_node_z_to_dir(n: Node3D, dir: Vector3) -> void:
	var fwd: Vector3 = dir
	if fwd.length_squared() < 0.0001:
		fwd = Vector3(0.0, 0.0, 1.0)
	else:
		fwd = fwd.normalized()
	var up_ref: Vector3 = Vector3.UP if absf(fwd.y) < 0.98 else Vector3(0.0, 0.0, -1.0)
	var right: Vector3 = up_ref.cross(fwd).normalized()
	var up_ortho: Vector3 = fwd.cross(right).normalized()
	n.basis = Basis(right, up_ortho, fwd)


func _xz_yaw(dir: Vector3) -> float:
	var dx: float = dir.x
	var dz: float = dir.z
	if dx * dx + dz * dz < 0.0001:
		return 0.0
	return atan2(dx, dz)


func _load_r36_shaders_and_assets() -> void:
	if _sh_slash == null:
		_sh_slash = ResourceLoader.load(SHADER_SLASH_ARC_PATH) as Shader
	if _sh_nova == null:
		_sh_nova = ResourceLoader.load(SHADER_ENERGY_NOVA_PATH) as Shader
	if _sh_ground == null:
		_sh_ground = ResourceLoader.load(SHADER_GROUND_RUNE_PATH) as Shader
	if _sh_tether == null:
		_sh_tether = ResourceLoader.load(SHADER_TETHER_STREAM_PATH) as Shader

	if _scorch_decal_tex == null:
		var abs_sc: String = ProjectSettings.globalize_path(SCORCH_DECAL_TEX_PATH)
		if FileAccess.file_exists(abs_sc):
			var img: Image = Image.load_from_file(abs_sc)
			if img != null and not img.is_empty():
				_scorch_decal_tex = ImageTexture.create_from_image(img)
		elif ResourceLoader.exists(SCORCH_DECAL_TEX_PATH):
			var r_tex: Resource = ResourceLoader.load(SCORCH_DECAL_TEX_PATH)
			if r_tex is Texture2D:
				_scorch_decal_tex = r_tex as Texture2D


func _build_all_pools() -> void:
	_total_pooled_nodes = 0
	_total_mesh_instances = 0
	_total_materials = 0
	_custom_shader_material_count = 0

	_load_r36_shaders_and_assets()
	_meshes.build_particle_textures(_particle_textures)

	# Prebuild continuous-UV geometry
	_uv_ground_quad = PlaneMesh.new()
	_uv_ground_quad.size = Vector2(2.0, 2.0)

	_uv_slash_narrow = _meshes.build_uv_crescent_slash_mesh(104.0, 0.72, 1.04, 0.90, 0.06, 22)
	_uv_slash_med = _meshes.build_uv_crescent_slash_mesh(148.0, 0.70, 1.05, 0.90, 0.08, 28)
	_uv_slash_wide = _meshes.build_uv_crescent_slash_mesh(210.0, 0.68, 1.06, 0.90, 0.10, 32)
	_uv_vortex_funnel = _meshes.build_uv_vortex_funnel_mesh(28)
	_uv_ribbon_ring = _meshes.build_uv_ribbon_ring_mesh(0.84, 1.10, 0.22, 28)
	_uv_beam_cyl = _meshes.build_uv_beam_cylinder_mesh(0.72, 0.94, 2.10, 24)
	_uv_dome_shield = _meshes.build_uv_dome_shield_mesh(112.0, 0.78, 0.34, 16)
	_uv_hex_barrier = _meshes.build_uv_beam_cylinder_mesh(0.95, 1.06, 1.48, 6)
	_uv_lance_beam = _meshes.build_uv_lance_mesh(0.15, 0.28, 0.78, 12)
	_uv_tether_ribbon = _meshes.build_uv_tether_ribbon_mesh(18, 0.045, 0.34)
	_uv_cast_arc_ribbon = _meshes.build_uv_tether_ribbon_mesh(20, 0.095, 0.44)
	_uv_target_arrow = _meshes.build_uv_target_arrow_mesh(0.46, 0.64)
	_uv_parry_cross_star = _meshes.build_uv_cross_star_mesh(1.45, 0.085)
	_uv_spiral_ribbons = _meshes.build_uv_spiral_ribbons_mesh(24, 2.2, 0.052)
	_uv_prayer_ribbons = _meshes.build_uv_prayer_ribbons_mesh(24, 0.86, 2.80, 0.125)

	# 1. Restrained Bronze-Amber Target Corner-Bracket Ring (<= 0.40 opacity, ground >= 90% visible)
	_target_ring_root = _make_pool_root("TargetLockRing")
	_target_quad_mat = _make_vfx_shader_mat(_sh_ground, 3) as ShaderMaterial
	if _target_quad_mat != null:
		_target_quad_mat.set_shader_parameter("mode", 0)
		_target_quad_mat.set_shader_parameter("opacity", 0.38)
		_target_quad_mat.set_shader_parameter("edge_color", Color(0.76, 0.52, 0.18, 1.0))
		_target_quad_mat.set_shader_parameter("core_color", Color(0.92, 0.74, 0.34, 1.0))
	var target_mi: MeshInstance3D = _make_mesh_inst(_uv_ground_quad, _target_quad_mat, "TargetBracketQuad")
	_target_ring_root.add_child(target_mi)
	_target_ring_root.visible = false

	_target_overhead_mat = _make_unshaded_mat(Color(1.0, 0.88, 0.32, 0.95), false, 7)
	_target_overhead_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_target_overhead_arrow = _make_mesh_inst(_uv_target_arrow, _target_overhead_mat, "TargetOverheadArrow")
	_target_overhead_arrow.visible = false
	add_child(_target_overhead_arrow)

	# 2. Aggro Holder Whisper Ring + Light-Silk Arched Tether Ribbon
	_aggro_ring_root = _make_pool_root("AggroHolderRing")
	_aggro_quad_mat = _make_vfx_shader_mat(_sh_ground, 3) as ShaderMaterial
	if _aggro_quad_mat != null:
		_aggro_quad_mat.set_shader_parameter("mode", 1)
		_aggro_quad_mat.set_shader_parameter("opacity", 0.54)
		_aggro_quad_mat.set_shader_parameter("edge_color", Color(0.88, 0.22, 0.16, 1.0))
		_aggro_quad_mat.set_shader_parameter("core_color", Color(1.0, 0.78, 0.34, 1.0))
	_aggro_ring_inner = _make_mesh_inst(_uv_ground_quad, _aggro_quad_mat, "AggroWhisperQuad")
	_aggro_ring_root.add_child(_aggro_ring_inner)
	_aggro_ring_root.visible = false

	_tether_stream_mat = _make_vfx_shader_mat(_sh_tether, 4) as ShaderMaterial
	if _tether_stream_mat != null:
		_tether_stream_mat.set_shader_parameter("base_color", Color(0.95, 0.28, 0.14, 1.0))
		_tether_stream_mat.set_shader_parameter("core_color", Color(1.0, 0.88, 0.48, 1.0))
		_tether_stream_mat.set_shader_parameter("opacity", 0.86)
		_tether_stream_mat.set_shader_parameter("intensity", 2.15)
	_aggro_tether_mesh = _make_mesh_inst(_uv_tether_ribbon, _tether_stream_mat, "AggroLightSilkTether")
	add_child(_aggro_tether_mesh)
	_aggro_tether_mesh.visible = false

	# 3. Translucent Crimson-Amber Boss Telegraph Rune
	_telegraph_root = _make_pool_root("EnemyTelegraphRing")
	_telegraph_quad_mat = _make_vfx_shader_mat(_sh_ground, 3) as ShaderMaterial
	if _telegraph_quad_mat != null:
		_telegraph_quad_mat.set_shader_parameter("mode", 2)
		_telegraph_quad_mat.set_shader_parameter("opacity", 0.82)
		_telegraph_quad_mat.set_shader_parameter("edge_color", Color(0.94, 0.18, 0.12, 1.0))
		_telegraph_quad_mat.set_shader_parameter("core_color", Color(1.0, 0.84, 0.38, 1.0))
	_telegraph_border_mesh = _make_mesh_inst(_uv_ground_quad, _telegraph_quad_mat, "TelegraphRuneQuad")
	_telegraph_root.add_child(_telegraph_border_mesh)
	_telegraph_root.visible = false

	# 4. Enemy Guard Stance (Amber-Gold Energy Barrier + Ground Arcane Circle)
	_enemy_guard_root = _make_pool_root("EnemyGuardStance")
	_guard_barrier_mat = _make_vfx_shader_mat(_sh_nova, 5) as ShaderMaterial
	if _guard_barrier_mat != null:
		_guard_barrier_mat.set_shader_parameter("elem_style", 2)
		_guard_barrier_mat.set_shader_parameter("base_color", Color(0.90, 0.56, 0.14, 1.0))
		_guard_barrier_mat.set_shader_parameter("core_color", Color(1.0, 0.92, 0.48, 1.0))
		_guard_barrier_mat.set_shader_parameter("progress", 0.25)
		_guard_barrier_mat.set_shader_parameter("opacity", 0.74)
		_guard_barrier_mat.set_shader_parameter("intensity", 1.75)
	_guard_ground_mat = _make_vfx_shader_mat(_sh_ground, 3) as ShaderMaterial
	if _guard_ground_mat != null:
		_guard_ground_mat.set_shader_parameter("mode", 4)
		_guard_ground_mat.set_shader_parameter("opacity", 0.62)
		_guard_ground_mat.set_shader_parameter("edge_color", Color(0.92, 0.56, 0.12, 1.0))
		_guard_ground_mat.set_shader_parameter("core_color", Color(1.0, 0.92, 0.46, 1.0))
	_enemy_guard_root.add_child(_make_mesh_inst(_uv_hex_barrier, _guard_barrier_mat, "GuardEnergyBarrier"))
	var gg_mi: MeshInstance3D = _make_mesh_inst(_uv_ground_quad, _guard_ground_mat, "GuardGroundCircle")
	gg_mi.position = Vector3(0.0, 0.04, 0.0)
	_enemy_guard_root.add_child(gg_mi)
	_enemy_guard_root.visible = false

	# 5. Enemy Normal Windup Warning (Subtle Arcane Circle + Overhead Shrinking Halo)
	_enemy_windup_root = _make_pool_root("EnemyNormalWindup")
	_windup_ground_mat = _make_vfx_shader_mat(_sh_ground, 3) as ShaderMaterial
	if _windup_ground_mat != null:
		_windup_ground_mat.set_shader_parameter("mode", 4)
		_windup_ground_mat.set_shader_parameter("opacity", 0.56)
		_windup_ground_mat.set_shader_parameter("edge_color", Color(0.92, 0.20, 0.14, 1.0))
		_windup_ground_mat.set_shader_parameter("core_color", Color(1.0, 0.80, 0.30, 1.0))
	var wg_mi: MeshInstance3D = _make_mesh_inst(_uv_ground_quad, _windup_ground_mat, "WindupGroundCircle")
	wg_mi.position = Vector3(0.0, 0.038, 0.0)
	_enemy_windup_root.add_child(wg_mi)

	_windup_halo_mat = _make_vfx_shader_mat(_sh_nova, 6) as ShaderMaterial
	if _windup_halo_mat != null:
		_windup_halo_mat.set_shader_parameter("elem_style", 1)
		_windup_halo_mat.set_shader_parameter("base_color", Color(0.95, 0.24, 0.14, 1.0))
		_windup_halo_mat.set_shader_parameter("core_color", Color(1.0, 0.90, 0.42, 1.0))
		_windup_halo_mat.set_shader_parameter("progress", 0.22)
		_windup_halo_mat.set_shader_parameter("opacity", 0.82)
	_windup_halo_mi = _make_mesh_inst(_uv_ribbon_ring, _windup_halo_mat, "WindupOverheadHalo")
	_windup_halo_mi.position = Vector3(0.0, 1.55, 0.0)
	_enemy_windup_root.add_child(_windup_halo_mi)
	_enemy_windup_root.visible = false

	# 6. Pooled Hit Bursts (Crisp Impact Cross-Star Flash — ZERO closed floor rings!)
	for i: int in range(BURST_POOL_SIZE):
		var root_b: Node3D = _make_pool_root("HitBurst_%d" % i)
		root_b.visible = false
		var mat_halo: ShaderMaterial = _make_vfx_shader_mat(_sh_nova, 6) as ShaderMaterial
		if mat_halo != null:
			mat_halo.set_shader_parameter("u_edge_softness", 0.26)
			mat_halo.set_shader_parameter("edge_softness", 0.36)
		var star_mi: MeshInstance3D = _make_mesh_inst(_uv_parry_cross_star, mat_halo, "BurstCrossStar")
		star_mi.rotation_degrees = Vector3(14.0, float(i * 41), 18.0)
		root_b.add_child(star_mi)
		_burst_pool.append({
			"node": root_b,
			"star_mi": star_mi,
			"mat_halo": mat_halo,
			"color": Color.WHITE,
			"scale": 1.0,
			"spin_sign": 1.0 if (i % 2 == 0) else -1.0,
			"age": 0.0,
			"duration": 0.34,
			"active": false,
		})

	# 7. Pooled Wind-Cancel Arcane Circles + Swirling Vortex Ribbons
	for i: int in range(CANCEL_RING_POOL_SIZE):
		var root_c: Node3D = _make_pool_root("WindCancel_%d" % i)
		root_c.visible = false
		var mat_cg: ShaderMaterial = _make_vfx_shader_mat(_sh_ground, 4) as ShaderMaterial
		if mat_cg != null:
			mat_cg.set_shader_parameter("mode", 4)
		var mat_cr: ShaderMaterial = _make_vfx_shader_mat(_sh_nova, 5) as ShaderMaterial
		if mat_cr != null:
			mat_cr.set_shader_parameter("elem_style", 0)
		var g_mi: MeshInstance3D = _make_mesh_inst(_uv_ground_quad, mat_cg, "CancelArcaneQuad")
		g_mi.position = Vector3(0.0, -0.22, 0.0)
		var rib_mi: MeshInstance3D = _make_mesh_inst(_uv_ribbon_ring, mat_cr, "CancelSwirlRibbon")
		var vort_mi: MeshInstance3D = _make_mesh_inst(_uv_vortex_funnel, mat_cr, "CancelVortex")
		vort_mi.position = Vector3(0.0, -0.22, 0.0)
		root_c.add_child(g_mi)
		root_c.add_child(rib_mi)
		root_c.add_child(vort_mi)
		_cancel_pool.append({
			"node": root_c,
			"g_mi": g_mi,
			"rib_mi": rib_mi,
			"vort_mi": vort_mi,
			"mat_cg": mat_cg,
			"mat_cr": mat_cr,
			"base_y": 0.0,
			"age": 0.0,
			"duration": 0.48,
			"active": false,
		})

	# 8. Pooled Golden-Cyan Prayer Mandala + 3 Slender Ascending Light Ribbons
	for i: int in range(HEAL_POOL_SIZE):
		var root_h: Node3D = _make_pool_root("HealPulse_%d" % i)
		root_h.visible = false
		var mat_hg: ShaderMaterial = _make_vfx_shader_mat(_sh_ground, 3) as ShaderMaterial
		if mat_hg != null:
			mat_hg.set_shader_parameter("mode", 4)
		var mat_hb: ShaderMaterial = _make_vfx_shader_mat(_sh_tether, 5) as ShaderMaterial
		var g_mi: MeshInstance3D = _make_mesh_inst(_uv_ground_quad, mat_hg, "HealArcaneQuad")
		g_mi.position = Vector3(0.0, 0.032, 0.0)
		var ribbon_mi: MeshInstance3D = _make_mesh_inst(_uv_prayer_ribbons, mat_hb, "HealLightRibbons")
		root_h.add_child(g_mi)
		root_h.add_child(ribbon_mi)
		_heal_pool.append({
			"node": root_h,
			"g_mi": g_mi,
			"ribbon_mi": ribbon_mi,
			"mat_hg": mat_hg,
			"mat_hb": mat_hb,
			"age": 0.0,
			"duration": 0.65,
			"active": false,
		})

	# 9. Pooled Sweeping Crescent Slash Trails (`r36_vfx_slash_arc.gdshader`)
	for i: int in range(SLASH_POOL_SIZE):
		var root_s: Node3D = _make_pool_root("SlashArc_%d" % i)
		root_s.visible = false
		var mat_main: ShaderMaterial = _make_vfx_shader_mat(_sh_slash, 6) as ShaderMaterial
		var mat_sub: ShaderMaterial = _make_vfx_shader_mat(_sh_slash, 5) as ShaderMaterial
		var main_pivot: Node3D = _make_pool_root("MainSwing", root_s)
		var main_mi: MeshInstance3D = _make_mesh_inst(_uv_slash_med, mat_main, "MainSlashTrail")
		main_pivot.add_child(main_mi)
		var sub_pivot: Node3D = _make_pool_root("SubSwing", root_s)
		var sub_mi: MeshInstance3D = _make_mesh_inst(_uv_slash_narrow, mat_sub, "SubSlashTrail")
		sub_pivot.add_child(sub_mi)
		_slash_pool.append({
			"node": root_s,
			"main_pivot": main_pivot,
			"main_mi": main_mi,
			"sub_pivot": sub_pivot,
			"sub_mi": sub_mi,
			"mat_main": mat_main,
			"mat_sub": mat_sub,
			"color": Color.WHITE,
			"radius": 2.4,
			"heavy": false,
			"swing_sign": 1.0,
			"base_yaw": 0.0,
			"age": 0.0,
			"duration": 0.42,
			"active": false,
		})

	# 10. Pooled Pierce Wind-Arrow Beams + Twin Helical Spiral Air Ribbons
	for i: int in range(PIERCE_POOL_SIZE):
		var root_p: Node3D = _make_pool_root("PierceLance_%d" % i)
		root_p.visible = false
		var mat_lance: ShaderMaterial = _make_vfx_shader_mat(_sh_nova, 6) as ShaderMaterial
		var mat_spiral: ShaderMaterial = _make_vfx_shader_mat(_sh_tether, 5) as ShaderMaterial
		var beam_mi: MeshInstance3D = _make_mesh_inst(_uv_lance_beam, mat_lance, "PierceShaft")
		var spiral_mi: MeshInstance3D = _make_mesh_inst(_uv_spiral_ribbons, mat_spiral, "PierceSpiralRibbons")
		root_p.add_child(beam_mi)
		root_p.add_child(spiral_mi)
		_pierce_pool.append({
			"node": root_p,
			"beam_mi": beam_mi,
			"spiral_mi": spiral_mi,
			"mat_lance": mat_lance,
			"mat_spiral": mat_spiral,
			"color": Color.WHITE,
			"beam_len": 3.0,
			"width": 1.0,
			"is_auto": false,
			"age": 0.0,
			"duration": 0.44,
			"active": false,
		})

	# 10b. Pooled Kai Thunder Crossbow Bolts (electric-cyan/gold bolt head + lightning streak)
	for i: int in range(THUNDER_BOLT_POOL_SIZE):
		var root_tb: Node3D = _make_pool_root("ThunderBolt_%d" % i)
		root_tb.visible = false
		var mat_streak: ShaderMaterial = _make_vfx_shader_mat(_sh_tether, 7) as ShaderMaterial
		if mat_streak != null:
			mat_streak.set_shader_parameter("base_color", Color(0.16, 0.86, 1.0, 1.0))
			mat_streak.set_shader_parameter("core_color", Color(1.0, 0.94, 0.45, 1.0))
			mat_streak.set_shader_parameter("scroll_speed", 8.5)
			mat_streak.set_shader_parameter("pulse_freq", 11.0)
			mat_streak.set_shader_parameter("opacity", 0.96)
			mat_streak.set_shader_parameter("intensity", 2.75)
		var mat_head: ShaderMaterial = _make_vfx_shader_mat(_sh_nova, 7) as ShaderMaterial
		if mat_head != null:
			mat_head.set_shader_parameter("elem_style", 0)
			mat_head.set_shader_parameter("base_color", Color(0.22, 0.92, 1.0, 1.0))
			mat_head.set_shader_parameter("core_color", Color(1.0, 0.96, 0.56, 1.0))
			mat_head.set_shader_parameter("progress", 0.10)
			mat_head.set_shader_parameter("intensity", 2.85)
			mat_head.set_shader_parameter("opacity", 0.98)
		var streak_mi: MeshInstance3D = _make_mesh_inst(_uv_cast_arc_ribbon, mat_streak, "ThunderBoltStreak")
		var head_mi: MeshInstance3D = _make_mesh_inst(_uv_lance_beam, mat_head, "ThunderBoltHead")
		root_tb.add_child(streak_mi)
		root_tb.add_child(head_mi)
		_thunder_bolt_pool.append({
			"node": root_tb,
			"streak_mi": streak_mi,
			"head_mi": head_mi,
			"mat_streak": mat_streak,
			"mat_head": mat_head,
			"p_start": Vector3.ZERO,
			"p_end": Vector3.ZERO,
			"dist": 1.0,
			"scale_m": 1.0,
			"hit_burst_fired": false,
			"age": 0.0,
			"duration": 0.34,
			"active": false,
		})

	# 11. Pooled Elemental Swirling Vortex Novas (`r36_vfx_energy_nova.gdshader` + `r36_vfx_ground_rune.gdshader`)
	for i: int in range(NOVA_POOL_SIZE):
		var root_n: Node3D = _make_pool_root("AoeNova_%d" % i)
		root_n.visible = false
		var mat_ng: ShaderMaterial = _make_vfx_shader_mat(_sh_ground, 3) as ShaderMaterial
		if mat_ng != null:
			mat_ng.set_shader_parameter("mode", 4)
		var mat_vortex: ShaderMaterial = _make_vfx_shader_mat(_sh_nova, 5) as ShaderMaterial
		var mat_halo: ShaderMaterial = _make_vfx_shader_mat(_sh_nova, 6) as ShaderMaterial
		var mat_prayer: ShaderMaterial = _make_vfx_shader_mat(_sh_tether, 6) as ShaderMaterial
		var g_mi: MeshInstance3D = _make_mesh_inst(_uv_ground_quad, mat_ng, "NovaArcaneGround")
		g_mi.position = Vector3(0.0, 0.025, 0.0)
		var vortex_mi: MeshInstance3D = _make_mesh_inst(_uv_vortex_funnel, mat_vortex, "NovaVortexFunnel")
		var halo_a_mi: MeshInstance3D = _make_mesh_inst(_uv_ribbon_ring, mat_halo, "NovaSwirlRibbonA")
		var halo_b_mi: MeshInstance3D = _make_mesh_inst(_uv_ribbon_ring, mat_halo, "NovaSwirlRibbonB")
		var prayer_mi: MeshInstance3D = _make_mesh_inst(_uv_prayer_ribbons, mat_prayer, "NovaHolyRibbons")
		prayer_mi.visible = false
		root_n.add_child(g_mi)
		root_n.add_child(vortex_mi)
		root_n.add_child(halo_a_mi)
		root_n.add_child(halo_b_mi)
		root_n.add_child(prayer_mi)
		_nova_pool.append({
			"node": root_n,
			"g_mi": g_mi,
			"vortex_mi": vortex_mi,
			"halo_a_mi": halo_a_mi,
			"halo_b_mi": halo_b_mi,
			"prayer_mi": prayer_mi,
			"mat_ng": mat_ng,
			"mat_vortex": mat_vortex,
			"mat_halo": mat_halo,
			"mat_prayer": mat_prayer,
			"style": "wind",
			"elem_id": 0,
			"color": Color.WHITE,
			"accent": Color.WHITE,
			"radius": 3.0,
			"age": 0.0,
			"duration": 0.62,
			"active": false,
		})

	# 12. Pooled Taunt Bastions (Hex Energy Wall + Expanding Warcry Circle)
	for i: int in range(TAUNT_POOL_SIZE):
		var root_t: Node3D = _make_pool_root("TauntBastion_%d" % i)
		root_t.visible = false
		var mat_tb: ShaderMaterial = _make_vfx_shader_mat(_sh_nova, 5) as ShaderMaterial
		if mat_tb != null:
			mat_tb.set_shader_parameter("elem_style", 2)
		var mat_tg: ShaderMaterial = _make_vfx_shader_mat(_sh_ground, 3) as ShaderMaterial
		if mat_tg != null:
			mat_tg.set_shader_parameter("mode", 4)
		var bastion_mi: MeshInstance3D = _make_mesh_inst(_uv_hex_barrier, mat_tb, "TauntHexWall")
		var wave_mi: MeshInstance3D = _make_mesh_inst(_uv_ground_quad, mat_tg, "TauntWarcryCircle")
		wave_mi.position = Vector3(0.0, 0.03, 0.0)
		var ring_mi: MeshInstance3D = _make_mesh_inst(_uv_ribbon_ring, mat_tb, "TauntUpperHalo")
		ring_mi.position = Vector3(0.0, 1.35, 0.0)
		root_t.add_child(bastion_mi)
		root_t.add_child(wave_mi)
		root_t.add_child(ring_mi)
		_taunt_pool.append({
			"node": root_t,
			"bastion_mi": bastion_mi,
			"wave_mi": wave_mi,
			"ring_mi": ring_mi,
			"mat_tb": mat_tb,
			"mat_tg": mat_tg,
			"color": Color.WHITE,
			"radius": 3.6,
			"age": 0.0,
			"duration": 0.62,
			"active": false,
		})

	# 13. Pooled Buff Auras (Swirling Ascending Ribbon Vortex + Arcane Circle)
	for i: int in range(BUFF_POOL_SIZE):
		var root_bf: Node3D = _make_pool_root("BuffAura_%d" % i)
		root_bf.visible = false
		var mat_bv: ShaderMaterial = _make_vfx_shader_mat(_sh_nova, 5) as ShaderMaterial
		if mat_bv != null:
			mat_bv.set_shader_parameter("elem_style", 3)
		var mat_bg: ShaderMaterial = _make_vfx_shader_mat(_sh_ground, 3) as ShaderMaterial
		if mat_bg != null:
			mat_bg.set_shader_parameter("mode", 4)
		var g_mi: MeshInstance3D = _make_mesh_inst(_uv_ground_quad, mat_bg, "BuffGroundCircle")
		g_mi.position = Vector3(0.0, 0.025, 0.0)
		var vort_mi: MeshInstance3D = _make_mesh_inst(_uv_vortex_funnel, mat_bv, "BuffVortex")
		var halo_mi: MeshInstance3D = _make_mesh_inst(_uv_ribbon_ring, mat_bv, "BuffRisingHalo")
		root_bf.add_child(g_mi)
		root_bf.add_child(vort_mi)
		root_bf.add_child(halo_mi)
		_buff_pool.append({
			"node": root_bf,
			"g_mi": g_mi,
			"vort_mi": vort_mi,
			"halo_mi": halo_mi,
			"mat_bv": mat_bv,
			"mat_bg": mat_bg,
			"color": Color.WHITE,
			"age": 0.0,
			"duration": 0.60,
			"active": false,
		})

	# 14. Pooled Guard Buckler Shields & Vivid Amber-Gold Cross-Star Parry Flashes
	for i: int in range(GUARD_POOL_SIZE):
		var root_g: Node3D = _make_pool_root("GuardShield_%d" % i)
		root_g.visible = false
		var mat_sd: ShaderMaterial = _make_vfx_shader_mat(_sh_nova, 6) as ShaderMaterial
		if mat_sd != null:
			mat_sd.set_shader_parameter("elem_style", 3)
		var mat_ps: ShaderMaterial = _make_vfx_shader_mat(_sh_tether, 7) as ShaderMaterial
		var mat_pg: ShaderMaterial = _make_vfx_shader_mat(_sh_ground, 4) as ShaderMaterial
		if mat_pg != null:
			mat_pg.set_shader_parameter("mode", 4)
		var shield_mi: MeshInstance3D = _make_mesh_inst(_uv_dome_shield, mat_sd, "GuardEnergyDome")
		shield_mi.position = Vector3(0.0, 0.86, 0.18)
		var parry_star_mi: MeshInstance3D = _make_mesh_inst(_uv_parry_cross_star, mat_ps, "ParryCrossStar")
		parry_star_mi.position = Vector3(0.0, 0.95, 0.42)
		var parry_ground_mi: MeshInstance3D = _make_mesh_inst(_uv_ground_quad, mat_pg, "ParryGroundArcane")
		parry_ground_mi.position = Vector3(0.0, 0.04, 0.0)
		parry_ground_mi.visible = false
		root_g.add_child(shield_mi)
		root_g.add_child(parry_star_mi)
		root_g.add_child(parry_ground_mi)
		_guard_pool.append({
			"node": root_g,
			"shield_mi": shield_mi,
			"parry_star_mi": parry_star_mi,
			"parry_ground_mi": parry_ground_mi,
			"mat_sd": mat_sd,
			"mat_ps": mat_ps,
			"mat_pg": mat_pg,
			"is_parry": false,
			"age": 0.0,
			"duration": 0.50,
			"active": false,
		})

	# 15. Pooled Ground Impact Scorch Decals (Size 6)
	for i: int in range(SCORCH_POOL_SIZE):
		var mat_sc: ShaderMaterial = _make_vfx_shader_mat(_sh_ground, 4) as ShaderMaterial
		if mat_sc != null:
			mat_sc.set_shader_parameter("mode", 3)
			mat_sc.set_shader_parameter("opacity", 0.96)
			if _scorch_decal_tex != null:
				mat_sc.set_shader_parameter("decal_tex", _scorch_decal_tex)
				mat_sc.set_shader_parameter("use_decal_tex", true)
			else:
				mat_sc.set_shader_parameter("use_decal_tex", false)
		var sc_mi: MeshInstance3D = _make_mesh_inst(_uv_ground_quad, mat_sc, "GroundScorch_%d" % i)
		sc_mi.visible = false
		add_child(sc_mi)
		_scorch_pool.append({
			"node": sc_mi,
			"mat": mat_sc,
			"color": Color(0.18, 0.12, 0.08),
			"core_color": Color(1.0, 0.52, 0.18),
			"radius": 2.4,
			"age": 0.0,
			"duration": 4.5,
			"active": false,
		})

	# 16. 3 Pooled Dynamic Transient Battle OmniLight3Ds (shadow_enabled = false)
	for i: int in range(LIGHT_POOL_SIZE):
		var lt: OmniLight3D = OmniLight3D.new()
		lt.name = "BattleDynLight_%d" % i
		lt.shadow_enabled = false
		lt.omni_range = 8.0
		lt.omni_attenuation = 1.45
		lt.light_energy = 0.0
		lt.visible = false
		_total_pooled_nodes += 1
		add_child(lt)
		_light_pool.append({
			"light": lt,
			"peak_energy": 2.5,
			"age": 0.0,
			"duration": 0.35,
			"active": false,
		})

	# 17. Pooled Real GPUParticles3D Bursts (4 distinct types x 2 slots = 8 emitters)
	for ptype: String in ["spark", "petal", "dust", "star"]:
		for slot_i: int in range(PARTICLE_SLOTS_PER_TYPE):
			var gp: GPUParticles3D = _meshes.build_particle_emitter(_particle_textures, ptype, slot_i)
			_total_materials += 1
			_total_pooled_nodes += 1
			add_child(gp)
			_gpu_particle_pool.append({
				"type": ptype,
				"node": gp,
				"pm": gp.process_material as ParticleProcessMaterial,
				"age": 0.0,
				"duration": gp.lifetime + 0.15,
				"active": false,
			})

	# 18. Pooled Caster -> Target Energy Arcs (D.5 combat targeting clarity)
	for i: int in range(CAST_ARC_POOL_SIZE):
		var arc_mat: ShaderMaterial = _make_vfx_shader_mat(_sh_tether, 6) as ShaderMaterial
		if arc_mat != null:
			arc_mat.set_shader_parameter("base_color", Color(0.28, 0.88, 1.0, 1.0))
			arc_mat.set_shader_parameter("core_color", Color(1.0, 0.96, 0.68, 1.0))
			arc_mat.set_shader_parameter("scroll_speed", 4.2)
			arc_mat.set_shader_parameter("pulse_freq", 6.5)
			arc_mat.set_shader_parameter("opacity", 0.92)
			arc_mat.set_shader_parameter("intensity", 2.45)
		var arc_mi: MeshInstance3D = _make_mesh_inst(_uv_cast_arc_ribbon, arc_mat, "CastTargetArc_%d" % i)
		arc_mi.visible = false
		add_child(arc_mi)
		_cast_arc_pool.append({
			"node": arc_mi,
			"mat": arc_mat,
			"age": 0.0,
			"duration": 0.62,
			"active": false,
		})


func prewarm_gpu_particles_frame0(anchor_pos: Vector3) -> void:
	_ensure_init()
	for entry: Dictionary in _gpu_particle_pool:
		var gp: GPUParticles3D = entry["node"] as GPUParticles3D
		if gp != null and is_instance_valid(gp):
			_set_vfx_pos(gp, anchor_pos + Vector3(0.0, -4.0, 0.0))
			gp.scale = Vector3.ONE * 0.05
			gp.emitting = true


func set_cinema_clean_ground(active: bool) -> void:
	_ensure_init()
	_cinema_clean_ground = active
	if active:
		for n: Node3D in [_target_ring_root, _target_overhead_arrow, _aggro_ring_root, _aggro_tether_mesh, _telegraph_root, _enemy_windup_root]:
			if n != null:
				n.visible = false
		_clear_pool(_cast_arc_pool)


func spawn_battle_light(world_pos: Vector3, col: Color, peak_energy: float = 2.6, range_m: float = 8.2, duration: float = 0.38) -> void:
	_ensure_init()
	if _light_pool.is_empty():
		return
	var chosen_idx: int = -1
	for i: int in range(_light_pool.size()):
		if not bool(_light_pool[i]["active"]):
			chosen_idx = i
			break
	if chosen_idx < 0:
		chosen_idx = _light_cursor
		_light_cursor = (_light_cursor + 1) % _light_pool.size()
	var slot: Dictionary = _light_pool[chosen_idx]
	var lt: OmniLight3D = slot["light"] as OmniLight3D
	_set_vfx_pos(lt, world_pos + Vector3(0.0, 1.65, 0.0))
	lt.light_color = col
	lt.omni_range = clampf(range_m, 6.5, 10.5)
	lt.light_energy = clampf(peak_energy, 0.5, 1.95)
	lt.visible = true
	slot["peak_energy"] = lt.light_energy
	slot["age"] = 0.0
	slot["duration"] = clampf(duration, 0.25, 0.65)
	slot["active"] = true


func _emit_gpu_particles(ptype: String, world_pos: Vector3, col: Color, scale_m: float = 1.0) -> void:
	_ensure_init()
	var candidates: Array[int] = []
	for i: int in range(_gpu_particle_pool.size()):
		if str(_gpu_particle_pool[i]["type"]) == ptype:
			candidates.append(i)
	if candidates.is_empty():
		return
	var cur: int = int(_gpu_type_cursors.get(ptype, 0)) % candidates.size()
	var slot_idx: int = candidates[cur]
	_gpu_type_cursors[ptype] = (cur + 1) % candidates.size()

	var slot: Dictionary = _gpu_particle_pool[slot_idx]
	var gp: GPUParticles3D = slot["node"] as GPUParticles3D
	var pm: ParticleProcessMaterial = slot["pm"] as ParticleProcessMaterial
	if gp == null or not is_instance_valid(gp):
		return
	_set_vfx_pos(gp, world_pos)
	gp.scale = Vector3.ONE * clampf(scale_m, 0.55, 2.4)
	if pm != null:
		pm.color = col
	gp.emitting = false
	gp.restart()
	gp.emitting = true
	slot["age"] = 0.0
	slot["active"] = true


func spawn_ground_scorch(pos: Vector3, radius: float = 2.95, col: Color = Color(0.035, 0.020, 0.014), duration: float = 4.5) -> void:
	_ensure_init()
	if _scorch_pool.is_empty():
		return
	var slot: Dictionary = _scorch_pool[_scorch_cursor]
	_scorch_cursor = (_scorch_cursor + 1) % _scorch_pool.size()
	var sc_mi: MeshInstance3D = slot["node"] as MeshInstance3D
	var r: float = clampf(maxf(2.90, radius), 2.90, 6.8)
	_set_vfx_pos(sc_mi, Vector3(pos.x, pos.y + 0.028, pos.z))
	sc_mi.rotation = Vector3(0.0, float(_scorch_cursor) * 1.17, 0.0)
	sc_mi.scale = Vector3(r, 1.0, r)
	sc_mi.visible = true

	var soot_col: Color = Color(0.032, 0.018, 0.012)
	var ember_col: Color = Color(1.0, 0.62, 0.14).lerp(col, 0.10)
	var mat: ShaderMaterial = slot["mat"] as ShaderMaterial
	if mat != null:
		mat.render_priority = 4
		mat.set_shader_parameter("edge_color", soot_col)
		mat.set_shader_parameter("core_color", ember_col)
		mat.set_shader_parameter("fill_progress", 0.0)
		mat.set_shader_parameter("opacity", 0.96)
	slot["color"] = soot_col
	slot["core_color"] = ember_col
	slot["radius"] = r
	slot["age"] = 0.0
	slot["duration"] = maxf(1.2, duration)
	slot["active"] = true


func spawn_cinema_burst(pos: Vector3, elem_col: Color, mult: float = 2.0) -> void:
	_ensure_init()
	var radius: float = clampf(2.2 + mult * 0.48, 2.5, 4.2)
	var gold_mix: Color = elem_col.lerp(Color(1.0, 0.88, 0.42), 0.35)
	var cyan_edge: Color = elem_col.lerp(Color(0.32, 0.95, 1.0), 0.45)
	spawn_slash_arc(pos - Vector3(1.45, 0.0, 0.85), pos + Vector3(0.45, 0.0, 0.25), cyan_edge, 165.0, radius * 0.88, true)
	spawn_slash_arc(pos + Vector3(1.35, 0.0, 0.75), pos - Vector3(0.40, 0.0, 0.25), gold_mix, 155.0, radius * 0.82, true)
	spawn_ground_scorch(pos, radius * 0.68, elem_col.darkened(0.65), 4.2)
	_emit_gpu_particles("star", pos + Vector3(0.0, 0.95, 0.0), Color(1.0, 0.94, 0.56), 1.48)
	_emit_gpu_particles("spark", pos + Vector3(0.0, 0.82, 0.0), cyan_edge.lightened(0.30), 1.42)
	_emit_gpu_particles("petal", pos + Vector3(0.0, 0.60, 0.0), gold_mix, 1.12)
	spawn_battle_light(pos, gold_mix, 1.95, 10.2, 0.62)


func spawn_dust_puff(world_pos: Vector3, scale_m: float = 1.0, col: Color = Color(0.86, 0.78, 0.64, 0.92)) -> void:
	_emit_gpu_particles("dust", world_pos + Vector3(0.0, 0.12, 0.0), col, scale_m)


func _infer_elem_style_name(col: Color) -> String:
	if col.r > 0.78 and col.g < 0.55 and col.b < 0.35:
		return "flame"
	if col.r > 0.82 and col.g > 0.72 and col.b < 0.62:
		return "holy"
	if col.r > 0.68 and col.g > 0.46 and col.b < 0.26:
		return "earth"
	return "wind"


func _elem_style_to_id(style: String) -> int:
	match style.to_lower():
		"flame":
			return 1
		"earth":
			return 2
		"holy":
			return 3
		_:
			return 0


func update_target_ring(enemy_pos: Vector3, enemy_forward: Vector3, radius: float, visible_now: bool, player_sector: String, visual_h: float = -1.0) -> void:
	_ensure_init()
	if _target_ring_root == null:
		return
	if _cinema_clean_ground or not visible_now:
		_target_ring_root.visible = false
		if _target_overhead_arrow != null:
			_target_overhead_arrow.visible = false
		return
	_target_ring_root.visible = true

	var fwd_xz: Vector3 = Vector3(enemy_forward.x, 0.0, enemy_forward.z)
	if fwd_xz.length_squared() < 0.0001:
		fwd_xz = Vector3(0.0, 0.0, 1.0)
	else:
		fwd_xz = fwd_xz.normalized()

	var r: float = maxf(0.65, radius)
	_set_vfx_pos(_target_ring_root, Vector3(enemy_pos.x, enemy_pos.y + 0.036, enemy_pos.z))
	_target_ring_root.rotation = Vector3(0.0, atan2(fwd_xz.x, fwd_xz.z), 0.0)
	_target_ring_root.scale = Vector3(r, 1.0, r)

	if _target_quad_mat != null:
		var sid: int = 2 if player_sector == "rear" else (1 if player_sector == "flank" else 0)
		_target_quad_mat.set_shader_parameter("sector_id", sid)
		_target_quad_mat.set_shader_parameter("edge_color", Color(0.76, 0.52, 0.18, 1.0))
		_target_quad_mat.set_shader_parameter("core_color", Color(0.92, 0.74, 0.34, 1.0))
		_target_quad_mat.set_shader_parameter("opacity", 0.38)
	if visual_h > 0.0:
		update_target_overhead_arrow(enemy_pos, visual_h, true)


func update_target_overhead_arrow(enemy_pos: Vector3, visual_h: float, visible_now: bool) -> void:
	_ensure_init()
	if _target_overhead_arrow == null:
		return
	if _cinema_clean_ground or not visible_now:
		_target_overhead_arrow.visible = false
		return
	var base_h: float = maxf(1.25, visual_h)
	var bob_y: float = base_h + 0.56 + 0.14 * sin(_clock * 4.8)
	_target_overhead_arrow.visible = true
	_set_vfx_pos(_target_overhead_arrow, Vector3(enemy_pos.x, enemy_pos.y + bob_y, enemy_pos.z))
	var sc: float = clampf(0.86 + base_h * 0.14, 0.92, 1.48) * (1.0 + 0.08 * sin(_clock * 5.6))
	_target_overhead_arrow.scale = Vector3.ONE * sc
	_target_overhead_arrow.rotation = Vector3(0.0, _clock * 2.1, 0.0)
	if _target_overhead_mat != null:
		var glow_mix: float = 0.5 + 0.5 * sin(_clock * 6.0)
		_target_overhead_mat.albedo_color = Color(1.0, 0.86, 0.28, 0.96).lerp(Color(1.0, 0.98, 0.78, 1.0), glow_mix)


func update_aggro_ring(holder_pos: Vector3, visible_now: bool) -> void:
	_ensure_init()
	if _aggro_ring_root == null:
		return
	if _cinema_clean_ground or not visible_now:
		_aggro_ring_root.visible = false
		if _aggro_tether_mesh != null:
			_aggro_tether_mesh.visible = false
		return
	_aggro_ring_root.visible = true
	_set_vfx_pos(_aggro_ring_root, Vector3(holder_pos.x, holder_pos.y + 0.028, holder_pos.z))
	var pulse_s: float = 0.78 + 0.05 * sin(_clock * 4.5)
	_aggro_ring_root.scale = Vector3(pulse_s, 1.0, pulse_s)


func update_aggro_tether(enemy_pos: Vector3, holder_pos: Vector3, visible_now: bool) -> void:
	_ensure_init()
	if _aggro_tether_mesh == null:
		return
	if _cinema_clean_ground or not visible_now:
		_aggro_tether_mesh.visible = false
		return
	var p_a: Vector3 = enemy_pos + Vector3(0.0, 1.02, 0.0)
	var p_b: Vector3 = holder_pos + Vector3(0.0, 0.92, 0.0)
	var seg: Vector3 = p_b - p_a
	var dist: float = seg.length()
	if dist < 0.25:
		_aggro_tether_mesh.visible = false
		return
	_aggro_tether_mesh.visible = true
	_set_vfx_pos(_aggro_tether_mesh, p_a)
	_orient_node_z_to_dir(_aggro_tether_mesh, seg / dist)
	var arch_s: float = clampf(dist * 0.22, 0.55, 1.15)
	_aggro_tether_mesh.scale = Vector3(1.0, arch_s, dist)


func update_enemy_telegraph(center: Vector3, radius: float, progress: float, visible_now: bool) -> void:
	_ensure_init()
	if _telegraph_root == null:
		return
	if _cinema_clean_ground or not visible_now:
		_telegraph_root.visible = false
		return
	_telegraph_root.visible = true
	var r: float = maxf(0.85, radius)
	var p: float = clampf(progress, 0.0, 1.0)
	_set_vfx_pos(_telegraph_root, Vector3(center.x, center.y + 0.042, center.z))
	_telegraph_root.scale = Vector3(r, 1.0, r)
	if _telegraph_quad_mat != null:
		_telegraph_quad_mat.set_shader_parameter("fill_progress", p)
		_telegraph_quad_mat.set_shader_parameter("opacity", 0.74 if p >= 0.78 else 0.66)


func update_enemy_guard_stance(enemy_pos: Vector3, radius: float, visible_now: bool) -> void:
	_ensure_init()
	if _enemy_guard_root == null:
		return
	_enemy_guard_root.visible = visible_now
	if not visible_now:
		return
	var r: float = maxf(0.85, radius * 1.12)
	_set_vfx_pos(_enemy_guard_root, enemy_pos)
	var h_scale: float = clampf(0.88 + r * 0.14, 0.95, 1.32)
	_enemy_guard_root.scale = Vector3(r, h_scale, r)
	_enemy_guard_root.rotation = Vector3(0.0, _clock * 0.85, 0.0)


func update_enemy_normal_windup(enemy_pos: Vector3, progress: float, visible_now: bool) -> void:
	_ensure_init()
	if _enemy_windup_root == null:
		return
	if _cinema_clean_ground or not visible_now:
		_enemy_windup_root.visible = false
		return
	_enemy_windup_root.visible = true
	var p: float = clampf(progress, 0.0, 1.0)
	_set_vfx_pos(_enemy_windup_root, enemy_pos)

	if _windup_ground_mat != null:
		var g_s: float = lerpf(1.45, 0.85, p)
		_enemy_windup_root.scale = Vector3(g_s, 1.0, g_s)
		_windup_ground_mat.set_shader_parameter("fill_progress", p)
		_windup_ground_mat.set_shader_parameter("opacity", 0.68 if p >= 0.62 else 0.48)

	if _windup_halo_mi != null:
		var hs: float = lerpf(1.15, 0.42, p)
		_windup_halo_mi.scale = Vector3(hs, 1.0, hs)
		_windup_halo_mi.rotation.y = _clock * (3.2 + 5.0 * p)


func spawn_hit_burst(world_pos: Vector3, color: Color, scale_m: float = 1.0) -> void:
	_ensure_init()
	if not _burst_pool.is_empty():
		var slot: Dictionary = _burst_pool[_burst_cursor]
		_burst_cursor = (_burst_cursor + 1) % _burst_pool.size()
		var node: Node3D = slot["node"] as Node3D
		_set_vfx_pos(node, world_pos + Vector3(0.0, 0.14, 0.0))
		var init_sc: float = clampf(scale_m * 0.44, 0.34, 0.62)
		node.scale = Vector3.ONE * init_sc * 0.75
		node.rotation = Vector3.ZERO
		node.visible = true

		var mat_halo: ShaderMaterial = slot["mat_halo"] as ShaderMaterial
		if mat_halo != null:
			mat_halo.set_shader_parameter("elem_style", _elem_style_to_id(_infer_elem_style_name(color)))
			mat_halo.set_shader_parameter("base_color", _contrast_base_color(color, 1.0))
			mat_halo.set_shader_parameter("core_color", _bright_core_color(color, 0.84, 1.0))
			mat_halo.set_shader_parameter("progress", 0.08)
			mat_halo.set_shader_parameter("intensity", 2.65)
			mat_halo.set_shader_parameter("opacity", 0.76)

		slot["color"] = color
		slot["scale"] = init_sc
		slot["age"] = 0.0
		slot["duration"] = 0.34
		slot["active"] = true

	var spark_col: Color = color.lerp(Color(1.0, 0.88, 0.42), 0.65)
	_emit_gpu_particles("spark", world_pos + Vector3(0.0, 0.32, 0.0), spark_col, maxf(1.38, scale_m * 1.25))
	_emit_gpu_particles("star", world_pos + Vector3(0.0, 0.38, 0.0), Color(0.92, 0.98, 1.0, 1.0), maxf(1.22, scale_m * 1.15))
	if scale_m >= 0.90:
		spawn_battle_light(world_pos, spark_col, clampf(1.85 + scale_m * 0.25, 1.85, 2.35), 9.0, 0.36)


func spawn_wind_cancel_ring(world_pos: Vector3) -> void:
	_ensure_init()
	if not _cancel_pool.is_empty():
		var slot: Dictionary = _cancel_pool[_cancel_cursor]
		_cancel_cursor = (_cancel_cursor + 1) % _cancel_pool.size()
		var node: Node3D = slot["node"] as Node3D
		var start_pos: Vector3 = world_pos + Vector3(0.0, 0.24, 0.0)
		_set_vfx_pos(node, start_pos)
		node.scale = Vector3.ONE
		node.rotation = Vector3.ZERO
		node.visible = true

		# Slim tight caster ring (radius <= 1.2m, opacity <= 0.45) so enemies & scorch stay clear
		var vort_mi: MeshInstance3D = slot["vort_mi"] as MeshInstance3D
		if vort_mi != null:
			vort_mi.visible = false
		(slot["g_mi"] as MeshInstance3D).scale = Vector3(0.95, 1.0, 0.95)
		(slot["rib_mi"] as MeshInstance3D).scale = Vector3(0.92, 1.0, 0.92)
		var mat_cg: ShaderMaterial = slot["mat_cg"] as ShaderMaterial
		if mat_cg != null:
			mat_cg.set_shader_parameter("edge_color", Color(0.18, 0.86, 0.76, 1.0))
			mat_cg.set_shader_parameter("core_color", Color(1.0, 0.90, 0.46, 1.0))
			mat_cg.set_shader_parameter("opacity", 0.42)
		var mat_cr: ShaderMaterial = slot["mat_cr"] as ShaderMaterial
		if mat_cr != null:
			mat_cr.set_shader_parameter("base_color", Color(0.18, 0.88, 0.78, 1.0))
			mat_cr.set_shader_parameter("core_color", Color(1.0, 0.92, 0.50, 1.0))
			mat_cr.set_shader_parameter("progress", 0.12)
			mat_cr.set_shader_parameter("intensity", 1.75)
			mat_cr.set_shader_parameter("opacity", 0.44)

		slot["base_y"] = start_pos.y
		slot["age"] = 0.0
		slot["duration"] = 0.42
		slot["active"] = true

	_emit_gpu_particles("petal", world_pos + Vector3(0.0, 0.45, 0.0), Color(0.45, 1.0, 0.88, 1.0), 0.92)
	spawn_battle_light(world_pos, Color(0.36, 0.96, 0.82), 1.40, 7.2, 0.32)


func spawn_heal_pulse(world_pos: Vector3) -> void:
	_ensure_init()
	if not _heal_pool.is_empty():
		var slot: Dictionary = _heal_pool[_heal_cursor]
		_heal_cursor = (_heal_cursor + 1) % _heal_pool.size()
		var node: Node3D = slot["node"] as Node3D
		_set_vfx_pos(node, world_pos + Vector3(0.0, 0.01, 0.0))
		node.scale = Vector3.ONE
		node.rotation = Vector3.ZERO
		node.visible = true

		var g_mi: MeshInstance3D = slot["g_mi"] as MeshInstance3D
		g_mi.position = Vector3(0.0, 0.04, 0.0)
		g_mi.scale = Vector3(2.5, 1.0, 2.5)
		var mat_hg: ShaderMaterial = slot["mat_hg"] as ShaderMaterial
		if mat_hg != null:
			# Pure warm sunlit amber-gold prayer mandala (ZERO cyan tint!)
			mat_hg.set_shader_parameter("edge_color", Color(1.0, 0.72, 0.18, 1.0))
			mat_hg.set_shader_parameter("core_color", Color(1.0, 0.95, 0.52, 1.0))
			mat_hg.set_shader_parameter("opacity", 0.88)
		var mat_hb: ShaderMaterial = slot["mat_hb"] as ShaderMaterial
		if mat_hb != null:
			mat_hb.set_shader_parameter("base_color", Color(1.0, 0.76, 0.22, 1.0))
			mat_hb.set_shader_parameter("core_color", Color(1.0, 0.95, 0.56, 1.0))
			mat_hb.set_shader_parameter("scroll_speed", 2.6)
			mat_hb.set_shader_parameter("pulse_freq", 4.2)
			mat_hb.set_shader_parameter("opacity", 0.85)
			mat_hb.set_shader_parameter("intensity", 2.35)

		slot["age"] = 0.0
		slot["duration"] = 0.72
		slot["active"] = true

	_emit_gpu_particles("star", world_pos + Vector3(0.0, 1.05, 0.0), Color(1.0, 0.92, 0.44, 1.0), 1.25)
	_emit_gpu_particles("petal", world_pos + Vector3(0.0, 0.52, 0.0), Color(1.0, 0.90, 0.48, 1.0), 1.15)
	_emit_gpu_particles("spark", world_pos + Vector3(0.0, 0.78, 0.0), Color(1.0, 0.88, 0.42, 1.0), 1.08)
	spawn_battle_light(world_pos, Color(1.0, 0.90, 0.56), 1.75, 7.8, 0.48)


func spawn_slash_arc(caster_pos: Vector3, target_pos: Vector3, color: Color, arc_deg: float = 135.0, radius_m: float = 2.4, is_heavy: bool = false) -> void:
	_ensure_init()
	if not _slash_pool.is_empty():
		var slot: Dictionary = _slash_pool[_slash_cursor]
		var swing_sign: float = 1.0 if (_slash_cursor % 2 == 0) else -1.0
		_slash_cursor = (_slash_cursor + 1) % _slash_pool.size()

		var node: Node3D = slot["node"] as Node3D
		_set_vfx_pos(node, caster_pos + Vector3(0.0, 0.68, 0.0))
		var yaw: float = _xz_yaw(target_pos - caster_pos)
		node.rotation = Vector3(0.0, yaw, 0.0)
		node.scale = Vector3.ONE
		node.visible = true

		var main_mi: MeshInstance3D = slot["main_mi"] as MeshInstance3D
		var sub_mi: MeshInstance3D = slot["sub_mi"] as MeshInstance3D
		if arc_deg <= 115.0:
			main_mi.mesh = _uv_slash_narrow
		elif arc_deg <= 170.0:
			main_mi.mesh = _uv_slash_med
		else:
			main_mi.mesh = _uv_slash_wide
		sub_mi.visible = true

		var base_r: float = maxf(1.65, radius_m) * (1.20 if is_heavy else 1.06)
		var d_xz: float = Vector2(target_pos.x - caster_pos.x, target_pos.z - caster_pos.z).length()
		var r: float = base_r
		if d_xz > 1.0:
			r = minf(base_r, maxf(1.75, d_xz + 0.52))

		var main_pivot: Node3D = slot["main_pivot"] as Node3D
		main_pivot.rotation = Vector3(deg_to_rad(-2.0), deg_to_rad(-14.0 * swing_sign), deg_to_rad((7.5 if is_heavy else 5.5) * swing_sign))
		main_pivot.scale = Vector3(r * 1.02, 1.15, r * 1.02)

		var sub_pivot: Node3D = slot["sub_pivot"] as Node3D
		sub_pivot.visible = true
		sub_pivot.rotation = Vector3(deg_to_rad(10.0), deg_to_rad(-24.0 * swing_sign), deg_to_rad(-18.0 * swing_sign))
		sub_pivot.scale = Vector3(r * 0.84, 1.0, r * 0.84)

		var mat_main: ShaderMaterial = slot["mat_main"] as ShaderMaterial
		if mat_main != null:
			mat_main.set_shader_parameter("base_color", _contrast_base_color(color, 1.0))
			mat_main.set_shader_parameter("core_color", _bright_core_color(color, 0.88, 1.0))
			mat_main.set_shader_parameter("progress", 0.08)
			mat_main.set_shader_parameter("intensity", 3.20 if is_heavy else 2.75)
			mat_main.set_shader_parameter("opacity", 0.88 if is_heavy else 0.78)
			mat_main.set_shader_parameter("flip_dir", swing_sign)
			mat_main.set_shader_parameter("blend_mode", 0.58 if is_heavy else 0.35)
		var mat_sub: ShaderMaterial = slot["mat_sub"] as ShaderMaterial
		if mat_sub != null:
			mat_sub.set_shader_parameter("base_color", color.lerp(Color(0.36, 0.94, 1.0), 0.38))
			mat_sub.set_shader_parameter("core_color", Color(1.0, 0.96, 0.84, 1.0))
			mat_sub.set_shader_parameter("progress", 0.08)
			mat_sub.set_shader_parameter("intensity", 2.85 if is_heavy else 2.40)
			mat_sub.set_shader_parameter("opacity", 0.74 if is_heavy else 0.64)
			mat_sub.set_shader_parameter("flip_dir", swing_sign)
			mat_sub.set_shader_parameter("blend_mode", 0.55)

		slot["color"] = color
		slot["radius"] = r
		slot["heavy"] = is_heavy
		slot["swing_sign"] = swing_sign
		slot["base_yaw"] = yaw
		slot["age"] = 0.0
		slot["duration"] = 0.54 if is_heavy else 0.40
		slot["active"] = true

	var hit_pt: Vector3 = target_pos + Vector3(0.0, 0.78, 0.0)
	var spark_col: Color = color.lerp(Color(1.0, 0.86, 0.38), 0.62)
	_emit_gpu_particles("spark", hit_pt, spark_col, 1.62 if is_heavy else 1.38)
	_emit_gpu_particles("star", hit_pt, Color(0.92, 0.98, 1.0, 1.0), 1.35 if is_heavy else 1.15)
	if is_heavy:
		_emit_gpu_particles("dust", caster_pos + Vector3(0.0, 0.10, 0.0), Color(0.86, 0.78, 0.64, 0.90), 0.95)
	spawn_battle_light(hit_pt, spark_col, 2.25 if is_heavy else 1.90, 9.6 if is_heavy else 8.4, 0.40 if is_heavy else 0.34)


func spawn_pierce_lance(caster_pos: Vector3, target_pos: Vector3, color: Color, scale_m: float = 1.0) -> void:
	_ensure_init()
	if not _pierce_pool.is_empty():
		var slot: Dictionary = _pierce_pool[_pierce_cursor]
		_pierce_cursor = (_pierce_cursor + 1) % _pierce_pool.size()

		var p_start: Vector3 = caster_pos + Vector3(0.0, 0.95, 0.0)
		var p_end: Vector3 = target_pos + Vector3(0.0, 0.90, 0.0)
		var seg: Vector3 = p_end - p_start
		var dist: float = seg.length()
		var dir: Vector3 = seg / dist if dist > 0.08 else Vector3(0.0, 0.0, 1.0)

		var is_auto: bool = scale_m <= 0.78
		var sc: float = clampf(scale_m, 0.50, 2.2)
		var beam_len: float = clampf(maxf(0.95, dist - 0.55), 0.95, 16.0)
		var width: float = (sc * 0.28) if is_auto else (sc * 0.56)

		var node: Node3D = slot["node"] as Node3D
		_set_vfx_pos(node, p_start)
		_orient_node_z_to_dir(node, dir)
		node.scale = Vector3.ONE
		node.visible = true

		var beam_mi: MeshInstance3D = slot["beam_mi"] as MeshInstance3D
		beam_mi.scale = Vector3(width, width, beam_len * 0.96)
		var spiral_mi: MeshInstance3D = slot["spiral_mi"] as MeshInstance3D
		spiral_mi.visible = not is_auto
		spiral_mi.scale = Vector3(width * 1.35, width * 1.35, beam_len * 0.98)
		spiral_mi.rotation = Vector3.ZERO

		var elem_id: int = _elem_style_to_id(_infer_elem_style_name(color))
		var mat_l: ShaderMaterial = slot["mat_lance"] as ShaderMaterial
		if mat_l != null:
			mat_l.set_shader_parameter("elem_style", elem_id)
			mat_l.set_shader_parameter("base_color", _contrast_base_color(color, 1.0))
			mat_l.set_shader_parameter("core_color", _bright_core_color(color, 0.78, 1.0))
			mat_l.set_shader_parameter("progress", 0.08)
			mat_l.set_shader_parameter("intensity", 2.45)
			mat_l.set_shader_parameter("opacity", 0.84 if is_auto else 0.94)
		var mat_sp: ShaderMaterial = slot["mat_spiral"] as ShaderMaterial
		if mat_sp != null:
			mat_sp.set_shader_parameter("base_color", color)
			mat_sp.set_shader_parameter("core_color", _bright_core_color(color, 0.82, 1.0))
			mat_sp.set_shader_parameter("scroll_speed", 4.6)
			mat_sp.set_shader_parameter("pulse_freq", 6.5)
			mat_sp.set_shader_parameter("opacity", 0.88)
			mat_sp.set_shader_parameter("intensity", 2.25)

		slot["color"] = color
		slot["beam_len"] = beam_len
		slot["width"] = width
		slot["is_auto"] = is_auto
		slot["age"] = 0.0
		slot["duration"] = 0.36 if is_auto else 0.44
		slot["active"] = true

	if scale_m > 0.78:
		_emit_gpu_particles("spark", target_pos + Vector3(0.0, 0.92, 0.0), _bright_core_color(color, 0.62, 1.0), 1.38)
		_emit_gpu_particles("star", target_pos + Vector3(0.0, 0.95, 0.0), Color(0.92, 0.98, 1.0, 1.0), 1.24)
		spawn_battle_light(target_pos, color, 1.85, 8.6, 0.40)


func spawn_thunder_crossbow_bolt(caster_pos: Vector3, target_pos: Vector3, scale_m: float = 1.0) -> void:
	_ensure_init()
	var p_start: Vector3 = caster_pos + Vector3(0.0, 1.04, 0.0)
	var p_end: Vector3 = target_pos + Vector3(0.0, 1.02, 0.0)
	var seg: Vector3 = p_end - p_start
	var dist: float = seg.length()
	var dir: Vector3 = seg / dist if dist > 0.08 else Vector3(0.0, 0.0, 1.0)
	var sc: float = clampf(scale_m, 0.65, 1.8)

	if not _thunder_bolt_pool.is_empty():
		var slot: Dictionary = _thunder_bolt_pool[_thunder_bolt_cursor]
		_thunder_bolt_cursor = (_thunder_bolt_cursor + 1) % _thunder_bolt_pool.size()

		var node: Node3D = slot["node"] as Node3D
		_set_vfx_pos(node, p_start)
		_orient_node_z_to_dir(node, dir)
		node.scale = Vector3.ONE
		node.visible = true

		var streak_mi: MeshInstance3D = slot["streak_mi"] as MeshInstance3D
		if streak_mi != null:
			streak_mi.position = Vector3.ZERO
			streak_mi.scale = Vector3(1.65 * sc, clampf(dist * 0.24, 0.52, 1.45), maxf(0.45, dist))
		var head_mi: MeshInstance3D = slot["head_mi"] as MeshInstance3D
		if head_mi != null:
			head_mi.position = Vector3.ZERO
			head_mi.scale = Vector3(0.58 * sc, 0.58 * sc, 1.65 * sc)

		var mat_s: ShaderMaterial = slot["mat_streak"] as ShaderMaterial
		if mat_s != null:
			mat_s.set_shader_parameter("base_color", Color(0.16, 0.88, 1.0, 1.0))
			mat_s.set_shader_parameter("core_color", Color(1.0, 0.96, 0.52, 1.0))
			mat_s.set_shader_parameter("opacity", 1.0)
		var mat_h: ShaderMaterial = slot["mat_head"] as ShaderMaterial
		if mat_h != null:
			mat_h.set_shader_parameter("base_color", Color(0.24, 0.94, 1.0, 1.0))
			mat_h.set_shader_parameter("core_color", Color(1.0, 0.98, 0.62, 1.0))
			mat_h.set_shader_parameter("progress", 0.08)
			mat_h.set_shader_parameter("opacity", 1.0)

		slot["p_start"] = p_start
		slot["p_end"] = p_end
		slot["dist"] = maxf(0.45, dist)
		slot["scale_m"] = sc
		slot["hit_burst_fired"] = false
		slot["age"] = 0.0
		slot["duration"] = 0.60
		slot["active"] = true

	# Crisp cyan-gold muzzle flash + immediate lightning spark impact burst
	spawn_hit_burst(p_start, Color(0.28, 0.94, 1.0, 1.0), 0.78 * sc)
	_emit_gpu_particles("spark", p_start, Color(0.35, 0.95, 1.0, 1.0), 1.05 * sc)
	spawn_battle_light(p_start, Color(0.32, 0.94, 1.0), 1.7, 6.2, 0.48)
	spawn_hit_burst(p_end, Color(0.28, 0.92, 1.0, 1.0), 1.40 * sc)
	_emit_gpu_particles("spark", p_end, Color(1.0, 0.90, 0.35, 1.0), 1.55 * sc)
	_emit_gpu_particles("star", p_end, Color(0.42, 0.96, 1.0, 1.0), 1.38 * sc)
	spawn_battle_light(target_pos, Color(0.32, 0.92, 1.0), 2.5, 9.6, 0.60)


func spawn_aoe_nova(center_pos: Vector3, radius_m: float, color: Color, style: String = "wind") -> void:
	_ensure_init()
	var norm_style: String = style.to_lower()
	if norm_style not in ["flame", "earth", "wind", "holy"]:
		norm_style = "wind"

	var style_sig: Color = Color(0.24, 0.96, 0.74)
	if norm_style == "flame":
		style_sig = Color(1.0, 0.36, 0.12)
	elif norm_style == "earth":
		style_sig = Color(0.92, 0.66, 0.20)
	elif norm_style == "holy":
		style_sig = Color(1.0, 0.88, 0.38)

	var main_col: Color = color.lerp(style_sig, 0.30)
	var accent_col: Color = style_sig.lerp(Color(1.0, 0.95, 0.74), 0.42)
	var r: float = clampf(radius_m, 1.2, 8.5)
	var elem_id: int = _elem_style_to_id(norm_style)

	if not _nova_pool.is_empty():
		var slot: Dictionary = _nova_pool[_nova_cursor]
		_nova_cursor = (_nova_cursor + 1) % _nova_pool.size()

		var is_holy: bool = (norm_style == "holy")
		var node: Node3D = slot["node"] as Node3D
		_set_vfx_pos(node, center_pos + Vector3(0.0, 0.01 if is_holy else 0.04, 0.0))
		node.scale = Vector3.ONE
		node.rotation = Vector3.ZERO
		node.visible = true

		var g_mi: MeshInstance3D = slot["g_mi"] as MeshInstance3D
		g_mi.position = Vector3(0.0, 0.04 if is_holy else 0.025, 0.0)
		var prayer_r: float = maxf(2.5, r * 0.86) if is_holy else r * 0.84
		g_mi.scale = Vector3(prayer_r, 1.0, prayer_r)
		g_mi.visible = (norm_style != "flame")

		var vortex_mi: MeshInstance3D = slot["vortex_mi"] as MeshInstance3D
		var halo_a_mi: MeshInstance3D = slot["halo_a_mi"] as MeshInstance3D
		var halo_b_mi: MeshInstance3D = slot["halo_b_mi"] as MeshInstance3D
		var prayer_mi: MeshInstance3D = slot["prayer_mi"] as MeshInstance3D
		vortex_mi.visible = not is_holy
		halo_a_mi.visible = not is_holy
		halo_b_mi.visible = not is_holy
		prayer_mi.visible = is_holy
		var v_h: float = clampf(r * 0.56, 1.25, 2.65)
		if norm_style == "earth":
			v_h *= 0.74
		var v_r0: float = maxf(1.65, r * 0.74)
		vortex_mi.scale = Vector3(v_r0, v_h, v_r0)
		if is_holy:
			prayer_mi.scale = Vector3.ONE * clampf(r * 0.42, 1.0, 1.35)

		halo_a_mi.scale = Vector3(r * 0.86, 1.0, r * 0.86)
		halo_b_mi.scale = Vector3(r * 0.96, 1.0, r * 0.96)
		if norm_style == "wind":
			halo_a_mi.position = Vector3(0.0, 0.85, 0.0)
			halo_a_mi.rotation_degrees = Vector3(16.0, 0.0, 12.0)
			halo_b_mi.position = Vector3(0.0, 1.25, 0.0)
			halo_b_mi.rotation_degrees = Vector3(-16.0, 42.0, -14.0)
		elif norm_style == "earth":
			halo_a_mi.position = Vector3(0.0, 0.22, 0.0)
			halo_a_mi.rotation_degrees = Vector3(4.0, 0.0, 0.0)
			halo_b_mi.position = Vector3(0.0, 0.44, 0.0)
			halo_b_mi.rotation_degrees = Vector3(-4.0, 30.0, 0.0)
		else:
			halo_a_mi.position = Vector3(0.0, 0.42, 0.0)
			halo_a_mi.rotation_degrees = Vector3(12.0, 0.0, -10.0)
			halo_b_mi.position = Vector3(0.0, 0.92, 0.0)
			halo_b_mi.rotation_degrees = Vector3(-10.0, 28.0, 10.0)

		var mat_ng: ShaderMaterial = slot["mat_ng"] as ShaderMaterial
		if mat_ng != null:
			if is_holy:
				mat_ng.set_shader_parameter("edge_color", Color(1.0, 0.72, 0.18, 1.0))
				mat_ng.set_shader_parameter("core_color", Color(1.0, 0.95, 0.52, 1.0))
				mat_ng.set_shader_parameter("opacity", 0.88)
			elif norm_style == "flame":
				mat_ng.set_shader_parameter("edge_color", main_col)
				mat_ng.set_shader_parameter("core_color", accent_col)
				mat_ng.set_shader_parameter("opacity", 0.0)
			else:
				mat_ng.set_shader_parameter("edge_color", main_col)
				mat_ng.set_shader_parameter("core_color", accent_col)
				mat_ng.set_shader_parameter("opacity", 0.20)
		var mat_pr: ShaderMaterial = slot["mat_prayer"] as ShaderMaterial
		if mat_pr != null and is_holy:
			mat_pr.set_shader_parameter("base_color", Color(1.0, 0.76, 0.22, 1.0))
			mat_pr.set_shader_parameter("core_color", Color(1.0, 0.95, 0.56, 1.0))
			mat_pr.set_shader_parameter("scroll_speed", 2.6)
			mat_pr.set_shader_parameter("pulse_freq", 4.2)
			mat_pr.set_shader_parameter("opacity", 0.85)
			mat_pr.set_shader_parameter("intensity", 2.35)
		var mat_vx: ShaderMaterial = slot["mat_vortex"] as ShaderMaterial
		if mat_vx != null:
			mat_vx.set_shader_parameter("elem_style", elem_id)
			mat_vx.set_shader_parameter("base_color", _contrast_base_color(main_col, 1.0))
			mat_vx.set_shader_parameter("core_color", accent_col)
			mat_vx.set_shader_parameter("progress", 0.08)
			mat_vx.set_shader_parameter("intensity", 2.15)
			mat_vx.set_shader_parameter("opacity", 0.22)
			mat_vx.set_shader_parameter("u_edge_softness", 0.0)
			mat_vx.set_shader_parameter("shield_grid", 0.0)
			mat_vx.set_shader_parameter("swirl_speed", 3.6 if norm_style == "wind" else 2.6)
		var mat_ha: ShaderMaterial = slot["mat_halo"] as ShaderMaterial
		if mat_ha != null:
			mat_ha.set_shader_parameter("elem_style", elem_id)
			mat_ha.set_shader_parameter("base_color", main_col)
			mat_ha.set_shader_parameter("core_color", accent_col)
			mat_ha.set_shader_parameter("progress", 0.08)
			mat_ha.set_shader_parameter("intensity", 2.40)
			mat_ha.set_shader_parameter("opacity", 0.74)
			mat_ha.set_shader_parameter("u_edge_softness", 0.0)
			mat_ha.set_shader_parameter("shield_grid", 0.0)

		slot["style"] = norm_style
		slot["elem_id"] = elem_id
		slot["color"] = main_col
		slot["accent"] = accent_col
		slot["radius"] = r
		slot["age"] = 0.0
		slot["duration"] = 0.72 if is_holy else 0.62
		slot["active"] = true

	if norm_style == "holy":
		_emit_gpu_particles("star", center_pos + Vector3(0.0, 1.05, 0.0), Color(1.0, 0.92, 0.44, 1.0), 1.25)
		_emit_gpu_particles("petal", center_pos + Vector3(0.0, 0.52, 0.0), Color(1.0, 0.90, 0.48, 1.0), 1.15)
		_emit_gpu_particles("spark", center_pos + Vector3(0.0, 0.78, 0.0), Color(1.0, 0.88, 0.42, 1.0), 1.08)
	else:
		_emit_gpu_particles("petal", center_pos + Vector3(0.0, 0.36, 0.0), accent_col, clampf(r * 0.42, 0.85, 1.8))
	if norm_style == "flame":
		_emit_gpu_particles("spark", center_pos + Vector3(0.0, 0.45, 0.0), Color(1.0, 0.78, 0.24, 1.0), 1.32)
	if norm_style == "earth" or norm_style == "flame":
		_emit_gpu_particles("dust", center_pos + Vector3(0.0, 0.14, 0.0), Color(0.84, 0.76, 0.62, 0.92), clampf(r * 0.40, 0.8, 1.6))
		spawn_ground_scorch(center_pos, maxf(2.95, r * 0.92), Color(1.0, 0.58, 0.14), 4.8)
	spawn_battle_light(center_pos, accent_col, 1.88, clampf(r * 2.4, 7.8, 10.5), 0.56)


func spawn_taunt_bastion(caster_pos: Vector3, radius_m: float, color: Color) -> void:
	_ensure_init()
	var amber_col: Color = color.lerp(Color(1.0, 0.72, 0.18), 0.48)
	var crimson_gold: Color = Color(1.0, 0.40, 0.16).lerp(amber_col, 0.38)
	var r: float = maxf(2.2, radius_m)

	if not _taunt_pool.is_empty():
		var slot: Dictionary = _taunt_pool[_taunt_cursor]
		_taunt_cursor = (_taunt_cursor + 1) % _taunt_pool.size()
		var node: Node3D = slot["node"] as Node3D
		_set_vfx_pos(node, caster_pos + Vector3(0.0, 0.04, 0.0))
		node.scale = Vector3.ONE
		node.rotation = Vector3.ZERO
		node.visible = true

		var mat_tb: ShaderMaterial = slot["mat_tb"] as ShaderMaterial
		if mat_tb != null:
			mat_tb.set_shader_parameter("base_color", _contrast_base_color(amber_col, 1.0))
			mat_tb.set_shader_parameter("core_color", Color(1.0, 0.92, 0.46, 1.0))
			mat_tb.set_shader_parameter("progress", 0.08)
			mat_tb.set_shader_parameter("intensity", 2.0)
			mat_tb.set_shader_parameter("opacity", 0.84)
		var mat_tg: ShaderMaterial = slot["mat_tg"] as ShaderMaterial
		if mat_tg != null:
			mat_tg.set_shader_parameter("edge_color", crimson_gold)
			mat_tg.set_shader_parameter("core_color", Color(1.0, 0.88, 0.40, 1.0))
			mat_tg.set_shader_parameter("opacity", 0.74)

		slot["color"] = amber_col
		slot["radius"] = r
		slot["age"] = 0.0
		slot["duration"] = 0.62
		slot["active"] = true

	_emit_gpu_particles("dust", caster_pos + Vector3(0.0, 0.12, 0.0), Color(0.92, 0.82, 0.62, 0.9), 1.1)
	spawn_battle_light(caster_pos, amber_col, 1.55, 8.0, 0.45)


func spawn_buff_aura(caster_pos: Vector3, color: Color) -> void:
	_ensure_init()
	if not _buff_pool.is_empty():
		var slot: Dictionary = _buff_pool[_buff_cursor]
		_buff_cursor = (_buff_cursor + 1) % _buff_pool.size()
		var node: Node3D = slot["node"] as Node3D
		_set_vfx_pos(node, caster_pos + Vector3(0.0, 0.04, 0.0))
		node.scale = Vector3.ONE
		node.rotation = Vector3.ZERO
		node.visible = true

		var mat_bv: ShaderMaterial = slot["mat_bv"] as ShaderMaterial
		if mat_bv != null:
			mat_bv.set_shader_parameter("elem_style", _elem_style_to_id(_infer_elem_style_name(color)))
			mat_bv.set_shader_parameter("base_color", _contrast_base_color(color, 1.0))
			mat_bv.set_shader_parameter("core_color", _bright_core_color(color, 0.68, 1.0))
			mat_bv.set_shader_parameter("progress", 0.06)
			mat_bv.set_shader_parameter("intensity", 1.95)
			mat_bv.set_shader_parameter("opacity", 0.84)
		var mat_bg: ShaderMaterial = slot["mat_bg"] as ShaderMaterial
		if mat_bg != null:
			mat_bg.set_shader_parameter("edge_color", color)
			mat_bg.set_shader_parameter("core_color", _bright_core_color(color, 0.65, 1.0))
			mat_bg.set_shader_parameter("opacity", 0.66)

		slot["color"] = color
		slot["age"] = 0.0
		slot["duration"] = 0.60
		slot["active"] = true

	_emit_gpu_particles("petal", caster_pos + Vector3(0.0, 0.35, 0.0), _bright_core_color(color, 0.45, 1.0), 0.92)


func spawn_guard_shield(caster_pos: Vector3, facing_dir: Vector3, is_parry_flash: bool = false) -> void:
	_ensure_init()
	var fwd_xz: Vector3 = Vector3(facing_dir.x, 0.0, facing_dir.z)
	fwd_xz = fwd_xz.normalized() if fwd_xz.length_squared() > 0.0001 else Vector3(0.0, 0.0, 1.0)
	var impact_pos: Vector3 = caster_pos + fwd_xz * 0.42 + Vector3(0.0, 0.95, 0.0)

	if not _guard_pool.is_empty():
		var slot: Dictionary = _guard_pool[_guard_cursor]
		_guard_cursor = (_guard_cursor + 1) % _guard_pool.size()
		var node: Node3D = slot["node"] as Node3D
		_set_vfx_pos(node, caster_pos)
		node.rotation = Vector3(0.0, _xz_yaw(fwd_xz), 0.0)
		node.scale = Vector3.ONE
		node.visible = true

		var shield_mi: MeshInstance3D = slot["shield_mi"] as MeshInstance3D
		var parry_star_mi: MeshInstance3D = slot["parry_star_mi"] as MeshInstance3D
		var parry_ground_mi: MeshInstance3D = slot["parry_ground_mi"] as MeshInstance3D
		shield_mi.visible = true
		parry_star_mi.visible = is_parry_flash
		parry_star_mi.position = Vector3(0.0, 0.95, 0.42)
		parry_star_mi.rotation = Vector3.ZERO
		parry_ground_mi.visible = false

		var mat_sd: ShaderMaterial = slot["mat_sd"] as ShaderMaterial
		if mat_sd != null:
			mat_sd.set_shader_parameter("elem_style", 3)
			mat_sd.set_shader_parameter("progress", 0.08)
			if is_parry_flash:
				mat_sd.set_shader_parameter("base_color", Color(0.28, 0.76, 1.0, 1.0))
				mat_sd.set_shader_parameter("core_color", Color(1.0, 0.94, 0.56, 1.0))
				mat_sd.set_shader_parameter("intensity", 1.75)
				mat_sd.set_shader_parameter("opacity", 0.34)
				mat_sd.set_shader_parameter("u_edge_softness", 0.30)
				mat_sd.set_shader_parameter("edge_softness", 0.36)
				mat_sd.set_shader_parameter("shield_grid", 0.28)
			else:
				mat_sd.set_shader_parameter("base_color", Color(0.18, 0.56, 0.95, 1.0))
				mat_sd.set_shader_parameter("core_color", Color(0.84, 0.96, 1.0, 1.0))
				mat_sd.set_shader_parameter("intensity", 1.85)
				mat_sd.set_shader_parameter("opacity", 0.72)
				mat_sd.set_shader_parameter("u_edge_softness", 0.28)
				mat_sd.set_shader_parameter("edge_softness", 0.26)
				mat_sd.set_shader_parameter("shield_grid", 0.88)

		var mat_ps: ShaderMaterial = slot["mat_ps"] as ShaderMaterial
		if mat_ps != null and is_parry_flash:
			mat_ps.set_shader_parameter("base_color", Color(1.0, 0.72, 0.14, 1.0))
			mat_ps.set_shader_parameter("core_color", Color(1.0, 0.95, 0.55, 1.0))
			mat_ps.set_shader_parameter("scroll_speed", 3.6)
			mat_ps.set_shader_parameter("pulse_freq", 4.0)
			mat_ps.set_shader_parameter("opacity", 0.95)
			mat_ps.set_shader_parameter("intensity", 3.20)

		slot["is_parry"] = is_parry_flash
		slot["age"] = 0.0
		slot["duration"] = 0.54 if is_parry_flash else 0.48
		slot["active"] = true

	if is_parry_flash:
		_emit_gpu_particles("star", impact_pos, Color(1.0, 0.95, 0.54, 1.0), 1.48)
		_emit_gpu_particles("spark", impact_pos, Color(1.0, 0.88, 0.32, 1.0), 1.46)
		_emit_gpu_particles("spark", impact_pos + fwd_xz * 0.14, Color(1.0, 0.94, 0.62, 1.0), 1.26)
		spawn_battle_light(impact_pos, Color(1.0, 0.88, 0.44), 1.85, 9.0, 0.50)
	else:
		spawn_battle_light(caster_pos, Color(0.38, 0.78, 1.0), 1.35, 6.8, 0.34)


func spawn_caster_target_arc(from_pos: Vector3, to_pos: Vector3, col: Color, duration: float = 0.62) -> void:
	_ensure_init()
	if _cinema_clean_ground or _cast_arc_pool.is_empty():
		return
	var p_a: Vector3 = from_pos + Vector3(0.0, 1.05, 0.0)
	var p_b: Vector3 = to_pos + Vector3(0.0, 1.05, 0.0)
	var seg: Vector3 = p_b - p_a
	var dist: float = seg.length()
	if dist < 0.25:
		return
	var slot: Dictionary = _cast_arc_pool[_cast_arc_cursor]
	_cast_arc_cursor = (_cast_arc_cursor + 1) % _cast_arc_pool.size()
	var arc_mi: MeshInstance3D = slot["node"] as MeshInstance3D
	if arc_mi == null:
		return
	arc_mi.visible = true
	_set_vfx_pos(arc_mi, p_a)
	_orient_node_z_to_dir(arc_mi, seg / dist)
	var arch_s: float = clampf(dist * 0.28, 0.72, 1.85)
	arc_mi.scale = Vector3(1.18, arch_s, dist)
	var base_c: Color = _contrast_base_color(col, 0.96)
	var core_c: Color = _bright_core_color(col, 0.64, 1.0)
	var mat: ShaderMaterial = slot["mat"] as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("base_color", base_c)
		mat.set_shader_parameter("core_color", core_c)
		mat.set_shader_parameter("scroll_speed", 4.6)
		mat.set_shader_parameter("pulse_freq", 7.0)
		mat.set_shader_parameter("opacity", 0.94)
		mat.set_shader_parameter("intensity", 2.55)
	slot["age"] = 0.0
	slot["duration"] = maxf(0.28, duration)
	slot["base_scale_x"] = 1.18
	slot["arch_s"] = arch_s
	slot["dist"] = dist
	slot["active"] = true


func _step_cast_arc_pool(dt: float) -> void:
	for slot: Dictionary in _cast_arc_pool:
		if not bool(slot["active"]):
			continue
		var age: float = float(slot["age"]) + dt
		var dur: float = float(slot["duration"])
		if age >= dur:
			slot["active"] = false
			var done_mi: Node3D = slot["node"] as Node3D
			if done_mi != null:
				done_mi.visible = false
			continue
		slot["age"] = age
		var t: float = age / dur
		var fade: float = 0.94 * (1.0 - t * t)
		var arc_mi: MeshInstance3D = slot["node"] as MeshInstance3D
		if arc_mi != null:
			var bx: float = float(slot.get("base_scale_x", 1.18)) * lerpf(1.15, 0.72, t)
			var ay: float = float(slot.get("arch_s", 1.0)) * lerpf(1.06, 0.88, t)
			var dz: float = float(slot.get("dist", 1.0))
			arc_mi.scale = Vector3(bx, ay, dz)
		var mat: ShaderMaterial = slot["mat"] as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter("opacity", maxf(0.0, fade))


func step(dt: float) -> void:
	_ensure_init()
	var step_dt: float = clampf(dt, 0.0, 0.1)
	_clock += step_dt

	if _enemy_guard_root != null and _enemy_guard_root.visible:
		_enemy_guard_root.rotation.y = _clock * 0.85
	if _guard_barrier_mat != null and _enemy_guard_root != null and _enemy_guard_root.visible:
		_guard_barrier_mat.set_shader_parameter("progress", 0.18 + 0.12 * sin(_clock * 4.2))

	_step_burst_pool(step_dt)
	_step_cancel_pool(step_dt)
	_step_heal_pool(step_dt)
	_step_slash_pool(step_dt)
	_step_pierce_pool(step_dt)
	_step_thunder_bolt_pool(step_dt)
	_step_nova_pool(step_dt)
	_step_taunt_pool(step_dt)
	_step_buff_pool(step_dt)
	_step_guard_pool(step_dt)
	_step_scorch_pool(step_dt)
	_step_cast_arc_pool(step_dt)
	_step_light_pool(step_dt)
	_step_gpu_particle_pool(step_dt)


func _step_burst_pool(dt: float) -> void:
	for slot: Dictionary in _burst_pool:
		if not bool(slot["active"]):
			continue
		var age: float = float(slot["age"]) + dt
		var dur: float = float(slot["duration"])
		if age >= dur:
			slot["active"] = false
			(slot["node"] as Node3D).visible = false
			continue
		slot["age"] = age
		var t: float = age / dur
		var ease_out: float = 1.0 - (1.0 - t) * (1.0 - t)
		var sc: float = float(slot["scale"]) * lerpf(0.65, 1.0, ease_out)
		(slot["node"] as Node3D).scale = Vector3.ONE * sc
		(slot["star_mi"] as Node3D).rotation.y += dt * 3.2 * float(slot["spin_sign"])
		var mat_h: ShaderMaterial = slot["mat_halo"] as ShaderMaterial
		if mat_h != null:
			mat_h.set_shader_parameter("progress", t)


func _step_cancel_pool(dt: float) -> void:
	for slot: Dictionary in _cancel_pool:
		if not bool(slot["active"]):
			continue
		var age: float = float(slot["age"]) + dt
		var dur: float = float(slot["duration"])
		if age >= dur:
			slot["active"] = false
			(slot["node"] as Node3D).visible = false
			continue
		slot["age"] = age
		var t: float = age / dur
		var ease_out: float = 1.0 - (1.0 - t) * (1.0 - t)
		var node_c: Node3D = slot["node"] as Node3D
		node_c.position.y = float(slot["base_y"]) + 0.14 * ease_out
		var gs: float = lerpf(0.62, 1.08, ease_out)
		(slot["g_mi"] as MeshInstance3D).scale = Vector3(gs, 1.0, gs)
		var rib: MeshInstance3D = slot["rib_mi"] as MeshInstance3D
		rib.scale = Vector3(gs * 0.94, 1.0, gs * 0.94)
		rib.rotation.y += dt * 4.5
		var mat_cg: ShaderMaterial = slot["mat_cg"] as ShaderMaterial
		if mat_cg != null:
			mat_cg.set_shader_parameter("opacity", 0.42 * (1.0 - t * t))
		var mat_cr: ShaderMaterial = slot["mat_cr"] as ShaderMaterial
		if mat_cr != null:
			mat_cr.set_shader_parameter("progress", clampf(0.12 + t * 0.78, 0.12, 0.96))
			mat_cr.set_shader_parameter("opacity", 0.44 * (1.0 - t * t))


func _step_heal_pool(dt: float) -> void:
	for slot: Dictionary in _heal_pool:
		if not bool(slot["active"]):
			continue
		var age: float = float(slot["age"]) + dt
		var dur: float = float(slot["duration"])
		if age >= dur:
			slot["active"] = false
			(slot["node"] as Node3D).visible = false
			continue
		slot["age"] = age
		var t: float = age / dur
		var ease_out: float = 1.0 - (1.0 - t) * (1.0 - t)
		(slot["g_mi"] as MeshInstance3D).scale = Vector3.ONE * lerpf(2.42, 2.68, ease_out)
		var r_mi: MeshInstance3D = slot["ribbon_mi"] as MeshInstance3D
		r_mi.rotation.y += dt * 2.4
		r_mi.scale = Vector3(lerpf(0.95, 1.16, ease_out), lerpf(0.78, 1.16, ease_out), lerpf(0.95, 1.16, ease_out))
		var mat_hg: ShaderMaterial = slot["mat_hg"] as ShaderMaterial
		if mat_hg != null:
			mat_hg.set_shader_parameter("opacity", 0.88 * (1.0 - t * t))
		var mat_hb: ShaderMaterial = slot["mat_hb"] as ShaderMaterial
		if mat_hb != null:
			mat_hb.set_shader_parameter("opacity", 0.85 * (1.0 - t * t))


func _step_slash_pool(dt: float) -> void:
	for slot: Dictionary in _slash_pool:
		if not bool(slot["active"]):
			continue
		var age: float = float(slot["age"]) + dt
		var dur: float = float(slot["duration"])
		if age >= dur:
			slot["active"] = false
			(slot["node"] as Node3D).visible = false
			continue
		slot["age"] = age
		var t: float = age / dur
		var inv: float = 1.0 - t
		var swing_ease: float = 1.0 - inv * inv * inv
		var r: float = float(slot["radius"])
		var sgn: float = float(slot["swing_sign"])
		var heavy: bool = bool(slot["heavy"])

		var main_pivot: Node3D = slot["main_pivot"] as Node3D
		main_pivot.rotation = Vector3(
			deg_to_rad(-2.0),
			deg_to_rad(lerpf(-16.0, 26.0, swing_ease) * sgn),
			deg_to_rad((7.5 if heavy else 5.5) * sgn)
		)
		var m_sc: float = r * lerpf(0.92, 1.14 if heavy else 1.06, swing_ease)
		main_pivot.scale = Vector3(m_sc, lerpf(1.0, 1.16, swing_ease), m_sc)

		var sub_pivot: Node3D = slot["sub_pivot"] as Node3D
		sub_pivot.rotation = Vector3(
			deg_to_rad(10.0),
			deg_to_rad(lerpf(-24.0, 18.0, swing_ease) * sgn),
			deg_to_rad(-18.0 * sgn)
		)
		var s_sc: float = r * lerpf(0.76, 0.94, swing_ease)
		sub_pivot.scale = Vector3(s_sc, 1.0, s_sc)

		var mat_main: ShaderMaterial = slot["mat_main"] as ShaderMaterial
		if mat_main != null:
			mat_main.set_shader_parameter("progress", t)
		var mat_sub: ShaderMaterial = slot["mat_sub"] as ShaderMaterial
		if mat_sub != null:
			mat_sub.set_shader_parameter("progress", clampf(t * 1.12, 0.0, 1.0))


func _step_pierce_pool(dt: float) -> void:
	for slot: Dictionary in _pierce_pool:
		if not bool(slot["active"]):
			continue
		var age: float = float(slot["age"]) + dt
		var dur: float = float(slot["duration"])
		if age >= dur:
			slot["active"] = false
			(slot["node"] as Node3D).visible = false
			continue
		slot["age"] = age
		var t: float = age / dur
		var thrust: float = minf(1.0, t / 0.22)
		var beam_len: float = float(slot["beam_len"])
		var width: float = float(slot["width"])
		var is_auto: bool = bool(slot.get("is_auto", false))

		var w_anim: float = width * lerpf(1.12, 0.36, t)
		var len_anim: float = beam_len * lerpf(0.84, 1.04, 1.0 - (1.0 - thrust) * (1.0 - thrust))
		(slot["beam_mi"] as MeshInstance3D).scale = Vector3(w_anim, w_anim, len_anim)

		var spiral_mi: MeshInstance3D = slot["spiral_mi"] as MeshInstance3D
		if not is_auto and spiral_mi != null:
			spiral_mi.scale = Vector3(w_anim * 1.45, w_anim * 1.45, len_anim)
			spiral_mi.rotation.z += dt * 9.5

		var mat_l: ShaderMaterial = slot["mat_lance"] as ShaderMaterial
		if mat_l != null:
			mat_l.set_shader_parameter("progress", t)
		var mat_sp: ShaderMaterial = slot["mat_spiral"] as ShaderMaterial
		if mat_sp != null and not is_auto:
			mat_sp.set_shader_parameter("opacity", 0.88 * (1.0 - t * t))


func _step_thunder_bolt_pool(dt: float) -> void:
	for slot: Dictionary in _thunder_bolt_pool:
		if not bool(slot["active"]):
			continue
		var age: float = float(slot["age"]) + dt
		var dur: float = float(slot["duration"])
		if age >= dur:
			slot["active"] = false
			var done_n: Node3D = slot["node"] as Node3D
			if done_n != null:
				done_n.visible = false
			continue
		slot["age"] = age
		var t: float = clampf(age / maxf(0.05, dur), 0.0, 1.0)
		var travel_t: float = clampf(t / 0.36, 0.0, 1.0)
		var dist: float = float(slot.get("dist", 1.0))
		var sc: float = float(slot.get("scale_m", 1.0))
		var head_mi: MeshInstance3D = slot["head_mi"] as MeshInstance3D
		if head_mi != null:
			head_mi.position = Vector3(0.0, 0.0, dist * travel_t)
			var h_scale: float = (1.0 - clampf((t - 0.34) / 0.66, 0.0, 1.0))
			head_mi.visible = h_scale > 0.05
			head_mi.scale = Vector3(0.58 * sc * h_scale, 0.58 * sc * h_scale, 1.65 * sc)
		var streak_mi: MeshInstance3D = slot["streak_mi"] as MeshInstance3D
		if streak_mi != null:
			var w_fade: float = lerpf(1.65, 0.45, t) * sc
			streak_mi.scale = Vector3(w_fade, clampf(dist * 0.24, 0.52, 1.45) * lerpf(1.0, 0.55, t), dist)
		var mat_s: ShaderMaterial = slot["mat_streak"] as ShaderMaterial
		if mat_s != null:
			mat_s.set_shader_parameter("opacity", 1.0 * (1.0 - pow(t, 1.8)))
		var mat_h: ShaderMaterial = slot["mat_head"] as ShaderMaterial
		if mat_h != null:
			mat_h.set_shader_parameter("progress", t)
			mat_h.set_shader_parameter("opacity", 1.0 * (1.0 - t * 0.9))


func _step_nova_pool(dt: float) -> void:
	for slot: Dictionary in _nova_pool:
		if not bool(slot["active"]):
			continue
		var age: float = float(slot["age"]) + dt
		var dur: float = float(slot["duration"])
		if age >= dur:
			slot["active"] = false
			(slot["node"] as Node3D).visible = false
			continue
		slot["age"] = age
		var t: float = age / dur
		var inv: float = 1.0 - t
		var ease_out: float = 1.0 - inv * inv * inv
		var r: float = float(slot["radius"])
		var norm_style: String = str(slot["style"])

		var g_s: float = lerpf(maxf(2.42, r * 0.84), maxf(2.68, r * 1.02), ease_out) if norm_style == "holy" else lerpf(r * 0.80, r * 1.12, ease_out)
		(slot["g_mi"] as MeshInstance3D).scale = Vector3(g_s, 1.0, g_s)

		var prayer_mi: MeshInstance3D = slot["prayer_mi"] as MeshInstance3D
		if norm_style == "holy" and prayer_mi != null:
			prayer_mi.rotation.y += dt * 2.4
			var pr_sc: float = clampf(r * 0.42, 1.0, 1.35)
			prayer_mi.scale = Vector3(pr_sc, pr_sc * lerpf(0.78, 1.14, ease_out), pr_sc)
			var mat_pr: ShaderMaterial = slot["mat_prayer"] as ShaderMaterial
			if mat_pr != null:
				mat_pr.set_shader_parameter("opacity", 0.85 * (1.0 - t * t))

		var vortex_mi: MeshInstance3D = slot["vortex_mi"] as MeshInstance3D
		var v_r: float = lerpf(r * 0.44, r * 0.66, ease_out) if norm_style == "holy" else lerpf(maxf(1.65, r * 0.72), maxf(2.15, r * 0.96), ease_out)
		var v_h: float = clampf(r * 0.56, 1.25, 2.65)
		if norm_style == "earth":
			v_h *= 0.74
		elif norm_style == "holy":
			v_h *= 1.18
		vortex_mi.scale = Vector3(v_r, v_h * lerpf(0.78, 1.18, ease_out), v_r)
		vortex_mi.rotation.y += dt * (4.2 if norm_style == "wind" else 2.6)

		var halo_a_mi: MeshInstance3D = slot["halo_a_mi"] as MeshInstance3D
		var halo_b_mi: MeshInstance3D = slot["halo_b_mi"] as MeshInstance3D
		var ha_s: float = lerpf(maxf(1.85, r * 0.82), maxf(2.45, r * 1.10), ease_out)
		var hb_s: float = lerpf(maxf(2.05, r * 0.90), maxf(2.65, r * 1.18), ease_out)
		halo_a_mi.scale = Vector3(ha_s, 1.0, ha_s)
		halo_b_mi.scale = Vector3(hb_s, 1.0, hb_s)
		halo_a_mi.rotation.y += dt * 5.2
		halo_b_mi.rotation.y -= dt * 5.8
		if norm_style == "holy":
			halo_a_mi.position.y = lerpf(1.15, 2.05, ease_out)
			halo_b_mi.position.y = lerpf(1.95, 2.95, ease_out)

		var mat_ng: ShaderMaterial = slot["mat_ng"] as ShaderMaterial
		if mat_ng != null:
			var ng_base_a: float = 0.88 if norm_style == "holy" else (0.0 if norm_style == "flame" else 0.20)
			mat_ng.set_shader_parameter("opacity", ng_base_a * (1.0 - t * t))
		var mat_vx: ShaderMaterial = slot["mat_vortex"] as ShaderMaterial
		if mat_vx != null:
			mat_vx.set_shader_parameter("progress", t)
		var mat_ha: ShaderMaterial = slot["mat_halo"] as ShaderMaterial
		if mat_ha != null:
			mat_ha.set_shader_parameter("progress", t)


func _step_taunt_pool(dt: float) -> void:
	for slot: Dictionary in _taunt_pool:
		if not bool(slot["active"]):
			continue
		var age: float = float(slot["age"]) + dt
		var dur: float = float(slot["duration"])
		if age >= dur:
			slot["active"] = false
			(slot["node"] as Node3D).visible = false
			continue
		slot["age"] = age
		var t: float = age / dur
		var ease_out: float = 1.0 - (1.0 - t) * (1.0 - t)
		var r: float = float(slot["radius"])

		var b_mi: MeshInstance3D = slot["bastion_mi"] as MeshInstance3D
		var b_sc: float = lerpf(0.95, 1.22, minf(1.0, t / 0.25))
		b_mi.scale = Vector3(b_sc, lerpf(0.88, 1.08, ease_out), b_sc)
		b_mi.rotation.y += dt * 1.8

		var w_sc: float = lerpf(maxf(1.0, r * 0.48), r * 1.08, ease_out)
		(slot["wave_mi"] as MeshInstance3D).scale = Vector3(w_sc, 1.0, w_sc)
		var r_mi: MeshInstance3D = slot["ring_mi"] as MeshInstance3D
		r_mi.position.y = lerpf(1.25, 1.85, ease_out)
		r_mi.scale = Vector3(lerpf(0.95, 1.32, ease_out), 1.0, lerpf(0.95, 1.32, ease_out))
		r_mi.rotation.y -= dt * 3.0

		var mat_tb: ShaderMaterial = slot["mat_tb"] as ShaderMaterial
		if mat_tb != null:
			mat_tb.set_shader_parameter("progress", t)
		var mat_tg: ShaderMaterial = slot["mat_tg"] as ShaderMaterial
		if mat_tg != null:
			mat_tg.set_shader_parameter("opacity", 0.74 * (1.0 - t * t))


func _step_buff_pool(dt: float) -> void:
	for slot: Dictionary in _buff_pool:
		if not bool(slot["active"]):
			continue
		var age: float = float(slot["age"]) + dt
		var dur: float = float(slot["duration"])
		if age >= dur:
			slot["active"] = false
			(slot["node"] as Node3D).visible = false
			continue
		slot["age"] = age
		var t: float = age / dur
		var ease_out: float = 1.0 - (1.0 - t) * (1.0 - t)
		(slot["g_mi"] as MeshInstance3D).scale = Vector3.ONE * lerpf(0.90, 1.22, ease_out)
		var vort: MeshInstance3D = slot["vort_mi"] as MeshInstance3D
		vort.scale = Vector3(lerpf(0.82, 1.05, ease_out), lerpf(0.75, 1.28, ease_out), lerpf(0.82, 1.05, ease_out))
		vort.rotation.y += dt * 3.8
		var halo: MeshInstance3D = slot["halo_mi"] as MeshInstance3D
		halo.position.y = lerpf(0.20, 1.95, ease_out)
		halo.rotation.y -= dt * 4.5
		halo.scale = Vector3(lerpf(0.88, 1.18, ease_out), 1.0, lerpf(0.88, 1.18, ease_out))
		var mat_bv: ShaderMaterial = slot["mat_bv"] as ShaderMaterial
		if mat_bv != null:
			mat_bv.set_shader_parameter("progress", t)
		var mat_bg: ShaderMaterial = slot["mat_bg"] as ShaderMaterial
		if mat_bg != null:
			mat_bg.set_shader_parameter("opacity", 0.66 * (1.0 - t * t))


func _step_guard_pool(dt: float) -> void:
	for slot: Dictionary in _guard_pool:
		if not bool(slot["active"]):
			continue
		var age: float = float(slot["age"]) + dt
		var dur: float = float(slot["duration"])
		if age >= dur:
			slot["active"] = false
			(slot["node"] as Node3D).visible = false
			continue
		slot["age"] = age
		var t: float = age / dur
		var ease_out: float = 1.0 - (1.0 - t) * (1.0 - t)
		var is_parry: bool = bool(slot["is_parry"])
		var mat_sd: ShaderMaterial = slot["mat_sd"] as ShaderMaterial
		if mat_sd != null:
			mat_sd.set_shader_parameter("progress", t)
		if not is_parry:
			var pop: float = lerpf(0.78, 1.06, minf(1.0, t / 0.16))
			(slot["shield_mi"] as MeshInstance3D).scale = Vector3(pop, pop, pop)
		else:
			var sh_mi: MeshInstance3D = slot["shield_mi"] as MeshInstance3D
			sh_mi.scale = Vector3.ONE * lerpf(0.88, 1.02, ease_out)
			var ps_mi: MeshInstance3D = slot["parry_star_mi"] as MeshInstance3D
			var ps: float = lerpf(0.96, 1.38, ease_out) * lerpf(1.0, 0.65, maxf(0.0, (t - 0.50) / 0.50))
			ps_mi.scale = Vector3(ps, ps, ps)
			ps_mi.rotation.z += dt * 1.4
			var mat_ps: ShaderMaterial = slot.get("mat_ps", null) as ShaderMaterial
			if mat_ps != null:
				mat_ps.set_shader_parameter("opacity", 0.95 * (1.0 - t * t))


func _step_scorch_pool(dt: float) -> void:
	for slot: Dictionary in _scorch_pool:
		if not bool(slot["active"]):
			continue
		var age: float = float(slot["age"]) + dt
		var dur: float = float(slot["duration"])
		if age >= dur:
			slot["active"] = false
			(slot["node"] as MeshInstance3D).visible = false
			continue
		slot["age"] = age
		var t: float = age / dur
		var mat: ShaderMaterial = slot["mat"] as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter("fill_progress", t)


func _step_light_pool(dt: float) -> void:
	for slot: Dictionary in _light_pool:
		if not bool(slot["active"]):
			continue
		var age: float = float(slot["age"]) + dt
		var dur: float = float(slot["duration"])
		var lt: OmniLight3D = slot["light"] as OmniLight3D
		if age >= dur:
			slot["active"] = false
			lt.light_energy = 0.0
			lt.visible = false
			continue
		slot["age"] = age
		var inv: float = 1.0 - (age / dur)
		lt.light_energy = float(slot["peak_energy"]) * inv * inv


func _step_gpu_particle_pool(dt: float) -> void:
	for slot: Dictionary in _gpu_particle_pool:
		if not bool(slot["active"]):
			continue
		var age: float = float(slot["age"]) + dt
		var dur: float = float(slot["duration"])
		if age >= dur:
			slot["active"] = false
			var gp: GPUParticles3D = slot["node"] as GPUParticles3D
			if gp != null and is_instance_valid(gp):
				gp.emitting = false
			continue
		slot["age"] = age


func _clear_pool(pool: Array[Dictionary]) -> void:
	for slot: Dictionary in pool:
		slot["active"] = false
		var n: Node3D = slot["node"] as Node3D
		if n != null:
			n.visible = false


func _count_active(pool: Array[Dictionary]) -> int:
	var c: int = 0
	for slot: Dictionary in pool:
		if bool(slot.get("active", false)):
			c += 1
	return c


func clear_all() -> void:
	if not _initialized:
		return
	_cinema_clean_ground = false
	for n: Node3D in [_target_ring_root, _target_overhead_arrow, _aggro_ring_root, _aggro_tether_mesh, _telegraph_root, _enemy_guard_root, _enemy_windup_root]:
		if n != null:
			n.visible = false
	_clear_pool(_burst_pool)
	_clear_pool(_cancel_pool)
	_clear_pool(_heal_pool)
	_clear_pool(_slash_pool)
	_clear_pool(_pierce_pool)
	_clear_pool(_thunder_bolt_pool)
	_clear_pool(_nova_pool)
	_clear_pool(_taunt_pool)
	_clear_pool(_buff_pool)
	_clear_pool(_guard_pool)
	_clear_pool(_scorch_pool)
	_clear_pool(_cast_arc_pool)
	for slot: Dictionary in _light_pool:
		slot["active"] = false
		var lt: OmniLight3D = slot["light"] as OmniLight3D
		if lt != null and is_instance_valid(lt):
			lt.light_energy = 0.0
			lt.visible = false
	for slot_p: Dictionary in _gpu_particle_pool:
		slot_p["active"] = false
		var gp: GPUParticles3D = slot_p["node"] as GPUParticles3D
		if gp != null and is_instance_valid(gp):
			gp.emitting = false


func get_vfx_diagnostics() -> Dictionary:
	_ensure_init()
	var pools: Dictionary = {
		"hit_burst": {"capacity": _burst_pool.size(), "active": _count_active(_burst_pool)},
		"wind_cancel": {"capacity": _cancel_pool.size(), "active": _count_active(_cancel_pool)},
		"heal_pulse": {"capacity": _heal_pool.size(), "active": _count_active(_heal_pool)},
		"slash_arc": {"capacity": _slash_pool.size(), "active": _count_active(_slash_pool)},
		"pierce_lance": {"capacity": _pierce_pool.size(), "active": _count_active(_pierce_pool)},
		"thunder_bolt": {"capacity": _thunder_bolt_pool.size(), "active": _count_active(_thunder_bolt_pool)},
		"aoe_nova": {"capacity": _nova_pool.size(), "active": _count_active(_nova_pool)},
		"taunt_bastion": {"capacity": _taunt_pool.size(), "active": _count_active(_taunt_pool)},
		"buff_aura": {"capacity": _buff_pool.size(), "active": _count_active(_buff_pool)},
		"guard_shield": {"capacity": _guard_pool.size(), "active": _count_active(_guard_pool)},
		"cast_arc": {"capacity": _cast_arc_pool.size(), "active": _count_active(_cast_arc_pool)},
	}
	var total_cap: int = 0
	var total_act: int = 0
	for k: Variant in pools.keys():
		var entry: Dictionary = pools[k] as Dictionary
		total_cap += int(entry["capacity"])
		total_act += int(entry["active"])
	return {
		"initialized": _initialized,
		"pools": pools,
		"total_pool_slots": total_cap,
		"total_active_slots": total_act,
		"total_pooled_nodes": _total_pooled_nodes,
		"total_mesh_instances": _total_mesh_instances,
		"total_materials": _total_materials,
		"persistent_visible": {
			"target_ring": _target_ring_root != null and _target_ring_root.visible,
			"target_overhead_arrow": _target_overhead_arrow != null and _target_overhead_arrow.visible,
			"aggro_ring": _aggro_ring_root != null and _aggro_ring_root.visible,
			"aggro_tether": _aggro_tether_mesh != null and _aggro_tether_mesh.visible,
			"telegraph": _telegraph_root != null and _telegraph_root.visible,
			"enemy_guard_stance": _enemy_guard_root != null and _enemy_guard_root.visible,
			"enemy_normal_windup": _enemy_windup_root != null and _enemy_windup_root.visible,
		},
		"r36": get_r36_vfx_diagnostics(),
	}


func get_r36_vfx_diagnostics() -> Dictionary:
	_ensure_init()
	var active_lights: int = 0
	for ls: Dictionary in _light_pool:
		if bool(ls.get("active", false)):
			active_lights += 1
	var active_scorches: int = _count_active(_scorch_pool)
	var active_gp: int = 0
	for gs: Dictionary in _gpu_particle_pool:
		if bool(gs.get("active", false)):
			active_gp += 1
	return {
		"custom_shader_material_count": _custom_shader_material_count,
		"gpu_particle_pool_count": _gpu_particle_pool.size(),
		"gpu_particle_types": ["spark", "petal", "dust", "star"],
		"dynamic_battle_light_count": _light_pool.size(),
		"scorch_decal_pool_count": _scorch_pool.size(),
		"cinema_clean_ground": _cinema_clean_ground,
		"active_dynamic_lights": active_lights,
		"active_scorches": active_scorches,
		"active_gpu_particles": active_gp,
		"shaders_loaded": {
			"slash_arc": _sh_slash != null,
			"energy_nova": _sh_nova != null,
			"ground_rune": _sh_ground != null,
			"tether_stream": _sh_tether != null,
		},
	}
