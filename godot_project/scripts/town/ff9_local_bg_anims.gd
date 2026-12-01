extends Node3D
class_name FF9LocalBgAnims

const WATER_SHADER_PATH := "res://shaders/ff9_water.gdshader"

var windmill_blades: Node3D = null
var windmill_speed_deg: float = 36.0

var _dynamic_root: Node3D = null
var _clothesline_banners_root: Node3D = null
var _forge_light: OmniLight3D = null
var _forge_ember_mat: StandardMaterial3D = null
var _time_acc: float = 0.0
var _export_hidden: bool = false

var _smoke_tex: ImageTexture = null
var _leaf_tex: ImageTexture = null
var _canopy_cluster_tex: ImageTexture = null


func setup(anchors: Dictionary, blades_node: Node3D) -> void:
	windmill_blades = blades_node
	for ch in get_children():
		ch.queue_free()

	_dynamic_root = Node3D.new()
	_dynamic_root.name = "LocalDynamicRoot"
	add_child(_dynamic_root)

	_clothesline_banners_root = Node3D.new()
	_clothesline_banners_root.name = "ClotheslineBanners"
	_dynamic_root.add_child(_clothesline_banners_root)

	_smoke_tex = _build_soft_smoke_texture()
	_leaf_tex = _build_painted_leaf_texture()
	_canopy_cluster_tex = _build_canopy_cluster_texture()

	_build_fountain_water_and_streams(anchors.get("fountain_center", Vector3(0.0, 0.0, 0.5)))
	if anchors.has("blacksmith_trough"):
		var tr: Dictionary = anchors["blacksmith_trough"]
		_build_trough_water(tr.get("pos", Vector3(-8.0, 0.68, -4.8)), tr.get("size", Vector2(0.56, 1.48)))

	for tree_info in anchors.get("trees", []):
		_build_tree_leaf_anims(tree_info)

	for line_info in anchors.get("clotheslines", []):
		_build_clothesline_banners(line_info)

	for ch_pos in anchors.get("chimneys", []):
		_build_chimney_smoke(ch_pos)

	if anchors.has("forge_fire"):
		_build_forge_fire(anchors["forge_fire"])


func set_whitebox_export_mode(exporting: bool) -> void:
	_export_hidden = exporting
	if _dynamic_root != null:
		_dynamic_root.visible = not exporting
	if windmill_blades != null:
		windmill_blades.visible = not exporting


func _process(delta: float) -> void:
	if _export_hidden:
		return
	_time_acc += delta

	if windmill_blades != null and windmill_blades.visible:
		windmill_blades.rotate_z(deg_to_rad(windmill_speed_deg) * delta)

	if _forge_light != null or _forge_ember_mat != null:
		var pulse := 0.5 + 0.5 * sin(_time_acc * 5.2) * 0.65 + 0.35 * sin(_time_acc * 11.7)
		var norm_p := clampf(pulse, 0.0, 1.0)
		if _forge_light != null:
			_forge_light.light_energy = lerpf(1.25, 2.35, norm_p)
		if _forge_ember_mat != null:
			_forge_ember_mat.emission_energy_multiplier = lerpf(1.1, 2.0, norm_p)


# ---------------------------------------------------------------------------
# 1. Water Surfaces & Fountain Streams
# ---------------------------------------------------------------------------
func _build_fountain_water_and_streams(center: Vector3) -> void:
	var water_shader := load(WATER_SHADER_PATH) as Shader
	if water_shader == null:
		return

	var f_anim := Node3D.new()
	f_anim.name = "FountainWaterAnims"
	f_anim.position = center
	_dynamic_root.add_child(f_anim)

	var pool_mat := ShaderMaterial.new()
	pool_mat.shader = water_shader
	pool_mat.set_shader_parameter("is_waterfall", false)
	pool_mat.set_shader_parameter("scroll_speed", 0.52)
	pool_mat.set_shader_parameter("ripple_scale", 7.0)
	pool_mat.set_shader_parameter("opacity_mul", 0.86)

	var tiers := [
		{"name": "LowerPool", "y": 0.805, "r": 1.92},
		{"name": "MidPool", "y": 1.995, "r": 1.10},
		{"name": "UpperPool", "y": 2.742, "r": 0.56},
	]
	for t in tiers:
		var mi := MeshInstance3D.new()
		mi.name = t["name"]
		var cm := CylinderMesh.new()
		cm.top_radius = float(t["r"])
		cm.bottom_radius = float(t["r"])
		cm.height = 0.015
		cm.radial_segments = 24
		mi.mesh = cm
		mi.position = Vector3(0.0, float(t["y"]), 0.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = pool_mat
		f_anim.add_child(mi)

	var fall_mat := ShaderMaterial.new()
	fall_mat.shader = water_shader
	fall_mat.set_shader_parameter("is_waterfall", true)
	fall_mat.set_shader_parameter("scroll_speed", 0.72)
	fall_mat.set_shader_parameter("opacity_mul", 0.88)

	# Upper bowl -> Mid bowl streams (4 streams)
	for i in range(4):
		var ang := deg_to_rad(45.0 + float(i) * 90.0)
		var stream := _create_curved_stream_mesh(0.24, 1.0, 0.08)
		var mi := MeshInstance3D.new()
		mi.name = "UpperStream_%d" % i
		mi.mesh = stream
		mi.position = Vector3(cos(ang) * 0.62, 2.68, sin(ang) * 0.62)
		mi.rotation.y = -ang + PI * 0.5
		mi.scale = Vector3(1.0, 0.72, 1.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = fall_mat
		f_anim.add_child(mi)

	# Mid bowl -> Lower basin streams (6 streams)
	for i in range(6):
		var ang := deg_to_rad(float(i) * 60.0 + 18.0)
		var stream := _create_curved_stream_mesh(0.32, 1.0, 0.14)
		var mi := MeshInstance3D.new()
		mi.name = "MidStream_%d" % i
		mi.mesh = stream
		mi.position = Vector3(cos(ang) * 1.16, 1.96, sin(ang) * 1.16)
		mi.rotation.y = -ang + PI * 0.5
		mi.scale = Vector3(1.0, 1.16, 1.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = fall_mat
		f_anim.add_child(mi)

	# Subtle mist/splash sparkles inside lower basin
	var splash := GPUParticles3D.new()
	splash.name = "FountainSplashMist"
	splash.position = Vector3(0.0, 0.88, 0.0)
	splash.amount = 26
	splash.lifetime = 0.85
	splash.visibility_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 4, 6))
	var splash_pm := ParticleProcessMaterial.new()
	splash_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	splash_pm.emission_ring_radius = 1.32
	splash_pm.emission_ring_inner_radius = 0.95
	splash_pm.emission_ring_height = 0.08
	splash_pm.emission_ring_axis = Vector3.UP
	splash_pm.direction = Vector3(0.0, 1.0, 0.0)
	splash_pm.spread = 38.0
	splash_pm.initial_velocity_min = 0.55
	splash_pm.initial_velocity_max = 1.05
	splash_pm.gravity = Vector3(0.0, -2.8, 0.0)
	splash_pm.scale_min = 0.10
	splash_pm.scale_max = 0.22
	var grad := Gradient.new()
	grad.set_color(0, Color(0.90, 0.98, 0.99, 0.0))
	grad.add_point(0.22, Color(0.90, 0.98, 0.99, 0.55))
	grad.set_color(grad.get_point_count() - 1, Color(0.82, 0.96, 0.97, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	splash_pm.color_ramp = gt
	splash.process_material = splash_pm

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _smoke_tex
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var qm := QuadMesh.new()
	qm.size = Vector2(0.55, 0.55)
	qm.material = mat
	splash.draw_pass_1 = qm
	f_anim.add_child(splash)


func _create_curved_stream_mesh(width: float, height: float, arc_out: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 8
	var cols := 3
	var hw := width * 0.5
	for r in range(rows):
		var v0 := float(r) / float(rows)
		var v1 := float(r + 1) / float(rows)
		var z0 := sin(v0 * PI * 0.55) * arc_out
		var z1 := sin(v1 * PI * 0.55) * arc_out
		var y0 := -v0 * height
		var y1 := -v1 * height
		for c in range(cols):
			var u0 := float(c) / float(cols)
			var u1 := float(c + 1) / float(cols)
			var x0 := lerpf(-hw, hw, u0)
			var x1 := lerpf(-hw, hw, u1)
			var p00 := Vector3(x0, y0, z0)
			var p10 := Vector3(x1, y0, z0)
			var p01 := Vector3(x0, y1, z1)
			var p11 := Vector3(x1, y1, z1)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
	st.generate_normals()
	return st.commit()


func _build_trough_water(pos: Vector3, size_xz: Vector2) -> void:
	var water_shader := load(WATER_SHADER_PATH) as Shader
	if water_shader == null:
		return
	var mat := ShaderMaterial.new()
	mat.shader = water_shader
	mat.set_shader_parameter("is_waterfall", false)
	mat.set_shader_parameter("scroll_speed", 0.34)
	mat.set_shader_parameter("ripple_scale", 5.2)
	mat.set_shader_parameter("opacity_mul", 0.84)
	mat.set_shader_parameter("shallow_color", Color(0.32, 0.72, 0.72, 0.80))
	mat.set_shader_parameter("deep_color", Color(0.18, 0.48, 0.54, 0.88))

	var mi := MeshInstance3D.new()
	mi.name = "BlacksmithTroughWater"
	var pm := PlaneMesh.new()
	pm.size = size_xz
	mi.mesh = pm
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = mat
	_dynamic_root.add_child(mi)


# ---------------------------------------------------------------------------
# 2. Trees: Drifting Falling Leaves + Sunlit Canopy Highlight Sway Cards
# ---------------------------------------------------------------------------
func _build_tree_leaf_anims(info: Dictionary) -> void:
	var tpos: Vector3 = info.get("pos", Vector3.ZERO)
	var radius: float = float(info.get("canopy_radius", 1.5))
	var tname: String = str(info.get("name", "Tree"))

	# Falling golden-green drifting leaves GPUParticles3D
	var leaves := GPUParticles3D.new()
	leaves.name = tname + "_FallingLeaves"
	leaves.position = tpos + Vector3(0.0, 2.75, 0.0)
	leaves.amount = 28
	leaves.lifetime = 4.6
	leaves.preprocess = 2.0
	leaves.visibility_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 6, 8))

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(radius * 0.95, 0.35, radius * 0.95)
	pm.direction = Vector3(0.45, -0.35, 0.25)
	pm.spread = 48.0
	pm.initial_velocity_min = 0.22
	pm.initial_velocity_max = 0.52
	pm.gravity = Vector3(0.14, -0.38, 0.08)
	pm.angular_velocity_min = -95.0
	pm.angular_velocity_max = 95.0
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.65
	pm.turbulence_noise_scale = 2.2
	pm.scale_min = 0.75
	pm.scale_max = 1.25

	var grad := Gradient.new()
	grad.set_color(0, Color("#B9CE56", 0.0))
	grad.add_point(0.15, Color("#C6D95E", 0.95))
	grad.add_point(0.65, Color("#89B448", 0.90))
	grad.set_color(grad.get_point_count() - 1, Color("#9EC44C", 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	leaves.process_material = pm

	var lmat := StandardMaterial3D.new()
	lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	lmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	lmat.vertex_color_use_as_albedo = true
	lmat.albedo_texture = _leaf_tex
	lmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var qm := QuadMesh.new()
	qm.size = Vector2(0.14, 0.14)
	qm.material = lmat
	leaves.draw_pass_1 = qm
	_dynamic_root.add_child(leaves)

	# Sunlit canopy highlight swaying leaf cluster cards (sitting just outside canopy outer edge)
	var canopy_sh := Shader.new()
	canopy_sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, fog_disabled;
uniform sampler2D cluster_tex : source_color, filter_linear;
uniform vec4 tint_col : source_color = vec4(0.58, 0.66, 0.30, 0.62);
uniform float phase = 0.0;
void vertex() {
	float sway = sin(TIME * 1.9 + phase + VERTEX.x * 2.5) * 0.075 * (1.0 - UV.y);
	VERTEX.x += sway;
	VERTEX.z += cos(TIME * 1.5 + phase) * 0.045 * (1.0 - UV.y);
}
void fragment() {
	vec4 tx = texture(cluster_tex, UV);
	if (tx.a < 0.18) {
		discard;
	}
	ALBEDO = tx.rgb * tint_col.rgb * 0.72;
	ALPHA = tx.a * tint_col.a;
}
"""
	var offsets := [
		{"off": Vector3(-radius * 0.72, 3.85, radius * 0.58), "rot": Vector3(12, 24, -10), "phase": 0.4},
		{"off": Vector3(radius * 0.45, 4.05, radius * 0.65), "rot": Vector3(10, -18, 8), "phase": 1.9},
		{"off": Vector3(-radius * 0.85, 2.95, -0.15), "rot": Vector3(8, 65, -8), "phase": 3.1},
	]
	for idx in range(offsets.size()):
		var od: Dictionary = offsets[idx]
		var mat := ShaderMaterial.new()
		mat.shader = canopy_sh
		mat.set_shader_parameter("cluster_tex", _canopy_cluster_tex)
		mat.set_shader_parameter("phase", float(od["phase"]))
		mat.set_shader_parameter("tint_col", Color(0.84, 0.90, 0.46, 0.78) if idx < 2 else Color(0.68, 0.82, 0.40, 0.72))

		var card := MeshInstance3D.new()
		card.name = "%s_LeafSway_%d" % [tname, idx]
		var pm_c := QuadMesh.new()
		pm_c.size = Vector2(0.85, 0.68)
		pm_c.subdivide_width = 4
		pm_c.subdivide_depth = 3
		card.mesh = pm_c
		card.position = tpos + (od["off"] as Vector3)
		card.rotation_degrees = od["rot"]
		card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		card.material_override = mat
		_dynamic_root.add_child(card)


# ---------------------------------------------------------------------------
# 3. Swaying Clothesline Banners (South Avenue & SW Inn Courtyard)
# ---------------------------------------------------------------------------
func _build_clothesline_banners(line_info: Dictionary) -> void:
	var p_a: Vector3 = line_info.get("start", Vector3.ZERO)
	var p_b: Vector3 = line_info.get("end", Vector3.RIGHT)
	var sag: float = float(line_info.get("sag", 0.34))
	var lname: String = str(line_info.get("name", "Clothesline"))
	var dir := p_b - p_a
	var horiz_yaw := atan2(dir.x, dir.z) - PI * 0.5

	var banner_sh := Shader.new()
	banner_sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, fog_disabled;
uniform vec4 cloth_col : source_color = vec4(0.85, 0.48, 0.36, 1.0);
uniform float phase = 0.0;
void vertex() {
	float pin = UV.y * UV.y;
	float wave = sin(TIME * 2.8 + phase + UV.x * 3.5) * 0.14 * pin;
	float lift = cos(TIME * 2.2 + phase * 1.4) * 0.04 * pin;
	VERTEX.z += wave;
	VERTEX.x += lift;
}
void fragment() {
	float seam = smoothstep(0.46, 0.50, abs(UV.x - 0.5));
	ALBEDO = mix(cloth_col.rgb * 0.72, cloth_col.rgb * 0.55, seam * 0.35);
	ROUGHNESS = 0.92;
}
"""
	var colors := [
		Color("#EFE4CC"),
		Color("#83AC6E"),
		Color("#D87B5E"),
		Color("#7BA4C4"),
		Color("#E2AC4F"),
	]
	var ts := [0.18, 0.34, 0.50, 0.66, 0.82]
	for i in range(ts.size()):
		var t: float = ts[i]
		var rope_pt := p_a.lerp(p_b, t)
		rope_pt.y -= 4.0 * sag * t * (1.0 - t)
		var b_h := 0.78 if (i % 2 == 0) else 0.66
		var b_w := 0.52 if (i % 2 == 0) else 0.46

		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rows := 5
		var cols := 3
		for r in range(rows):
			var v0 := float(r) / float(rows)
			var v1 := float(r + 1) / float(rows)
			for c in range(cols):
				var u0 := float(c) / float(cols)
				var u1 := float(c + 1) / float(cols)
				var x0 := (u0 - 0.5) * b_w
				var x1 := (u1 - 0.5) * b_w
				var y0 := -v0 * b_h
				var y1 := -v1 * b_h
				st.set_uv(Vector2(u0, v0)); st.add_vertex(Vector3(x0, y0, 0.0))
				st.set_uv(Vector2(u1, v0)); st.add_vertex(Vector3(x1, y0, 0.0))
				st.set_uv(Vector2(u1, v1)); st.add_vertex(Vector3(x1, y1, 0.0))
				st.set_uv(Vector2(u0, v0)); st.add_vertex(Vector3(x0, y0, 0.0))
				st.set_uv(Vector2(u1, v1)); st.add_vertex(Vector3(x1, y1, 0.0))
				st.set_uv(Vector2(u0, v1)); st.add_vertex(Vector3(x0, y1, 0.0))
		st.generate_normals()

		var mat := ShaderMaterial.new()
		mat.shader = banner_sh
		mat.set_shader_parameter("cloth_col", colors[i % colors.size()])
		mat.set_shader_parameter("phase", float(i) * 1.15)

		var mi := MeshInstance3D.new()
		mi.name = "%s_Flag_%d" % [lname, i]
		mi.mesh = st.commit()
		mi.position = rope_pt
		mi.rotation.y = horiz_yaw
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = mat
		_clothesline_banners_root.add_child(mi)


# ---------------------------------------------------------------------------
# 4. Chimney Smoke & Forge Hearth Glow
# ---------------------------------------------------------------------------
func _build_chimney_smoke(ch_info: Dictionary) -> void:
	var cpos: Vector3 = ch_info.get("pos", Vector3.ZERO)
	var cname: String = str(ch_info.get("name", "Chimney"))
	var rate: int = int(ch_info.get("amount", 20))

	var smoke := GPUParticles3D.new()
	smoke.name = cname + "_Smoke"
	smoke.position = cpos + Vector3(0.0, 0.12, 0.0)
	smoke.amount = rate
	smoke.lifetime = 3.8
	smoke.preprocess = 2.0
	smoke.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 10, 8))

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.22
	pm.direction = Vector3(0.22, 1.0, 0.10)
	pm.spread = 16.0
	pm.initial_velocity_min = 0.85
	pm.initial_velocity_max = 1.35
	pm.gravity = Vector3(0.18, 0.12, 0.06)
	pm.damping_min = 0.15
	pm.damping_max = 0.28
	pm.scale_min = 0.45
	pm.scale_max = 1.45

	var grad := Gradient.new()
	grad.set_color(0, Color(0.86, 0.82, 0.80, 0.0))
	grad.add_point(0.14, Color(0.84, 0.80, 0.78, 0.66))
	grad.add_point(0.65, Color(0.88, 0.84, 0.82, 0.38))
	grad.set_color(grad.get_point_count() - 1, Color(0.90, 0.87, 0.85, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	smoke.process_material = pm

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _smoke_tex
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var qm := QuadMesh.new()
	qm.size = Vector2(1.05, 1.05)
	qm.material = mat
	smoke.draw_pass_1 = qm
	_dynamic_root.add_child(smoke)


func _build_forge_fire(pos: Vector3) -> void:
	var fire_root := Node3D.new()
	fire_root.name = "BlacksmithForgeFire"
	fire_root.position = pos
	_dynamic_root.add_child(fire_root)

	_forge_ember_mat = StandardMaterial3D.new()
	_forge_ember_mat.albedo_color = Color("#FF8C32")
	_forge_ember_mat.emission_enabled = true
	_forge_ember_mat.emission = Color("#FF731E")
	_forge_ember_mat.emission_energy_multiplier = 1.65
	_forge_ember_mat.roughness = 0.7

	var ember := MeshInstance3D.new()
	ember.name = "ForgeEmberBed"
	var sm := SphereMesh.new()
	sm.radius = 0.42
	sm.height = 0.38
	ember.mesh = sm
	ember.scale = Vector3(1.1, 0.55, 1.2)
	ember.material_override = _forge_ember_mat
	fire_root.add_child(ember)

	_forge_light = OmniLight3D.new()
	_forge_light.name = "ForgeWarmLight"
	_forge_light.position = Vector3(0.35, 0.45, 0.0)
	_forge_light.light_color = Color("#FF9A3C")
	_forge_light.light_energy = 1.8
	_forge_light.omni_range = 4.2
	_forge_light.light_cull_mask = 2 # Warms nearby characters/props without washing painted bg!
	fire_root.add_child(_forge_light)

	var sparks := GPUParticles3D.new()
	sparks.name = "ForgeEmberSparks"
	sparks.position = Vector3(0.08, 0.18, 0.0)
	sparks.amount = 18
	sparks.lifetime = 1.15
	sparks.visibility_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 4, 4))

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.24
	pm.direction = Vector3(0.25, 1.0, 0.0)
	pm.spread = 28.0
	pm.initial_velocity_min = 0.65
	pm.initial_velocity_max = 1.35
	pm.gravity = Vector3(0.0, 0.35, 0.0)
	pm.scale_min = 0.45
	pm.scale_max = 0.95
	var grad := Gradient.new()
	grad.set_color(0, Color("#FFE27A", 0.95))
	grad.add_point(0.5, Color("#FF7D24", 0.85))
	grad.set_color(grad.get_point_count() - 1, Color("#C43B14", 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	sparks.process_material = pm

	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	smat.vertex_color_use_as_albedo = true
	smat.albedo_texture = _smoke_tex
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var qm := QuadMesh.new()
	qm.size = Vector2(0.11, 0.11)
	qm.material = smat
	sparks.draw_pass_1 = qm
	fire_root.add_child(sparks)


# ---------------------------------------------------------------------------
# Procedural Soft Painterly Textures (Smoke, Leaf, Canopy Cluster)
# ---------------------------------------------------------------------------
func _build_soft_smoke_texture() -> ImageTexture:
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c := Vector2(sz * 0.5, sz * 0.5)
	for y in range(sz):
		for x in range(sz):
			var p := Vector2(x + 0.5, y + 0.5)
			var d := p.distance_to(c) / (sz * 0.46)
			var ang := atan2(p.y - c.y, p.x - c.x)
			var wobble := 0.08 * sin(ang * 3.0) + 0.05 * cos(ang * 5.0)
			var a := clampf(1.0 - smoothstep_f(0.25, 1.0, d + wobble), 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a))
	return ImageTexture.create_from_image(img)


func _build_painted_leaf_texture() -> ImageTexture:
	var sz := 32
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in range(sz):
		for x in range(sz):
			var u := (float(x) + 0.5) / float(sz) * 2.0 - 1.0
			var v := (float(y) + 0.5) / float(sz) * 2.0 - 1.0
			# Pointed leaf silhouette along diagonal
			var rx := (u + v) * 0.7071
			var ry := (u - v) * 0.7071
			var d := (rx * rx) / 0.65 + (ry * ry) / 0.24
			var a := 1.0 - smoothstep_f(0.75, 1.0, d)
			var shade := clampf(0.95 - 0.15 * absf(ry), 0.75, 1.0)
			img.set_pixel(x, y, Color(shade, shade, shade, a))
	return ImageTexture.create_from_image(img)


func _build_canopy_cluster_texture() -> ImageTexture:
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var blobs: Array[Vector3] = [
		Vector3(0.50, 0.50, 0.26),
		Vector3(0.32, 0.56, 0.22),
		Vector3(0.68, 0.54, 0.22),
		Vector3(0.42, 0.34, 0.21),
		Vector3(0.60, 0.36, 0.20),
	]
	for y in range(sz):
		for x in range(sz):
			var u := (float(x) + 0.5) / float(sz)
			var v := (float(y) + 0.5) / float(sz)
			var max_a := 0.0
			for b: Vector3 in blobs:
				var d: float = Vector2(u - b.x, v - b.y).length() / b.z
				var a := 1.0 - smoothstep_f(0.65, 1.0, d)
				max_a = maxf(max_a, a)
			var col_v := clampf(0.88 + 0.12 * (1.0 - v), 0.75, 1.0)
			img.set_pixel(x, y, Color(col_v, col_v, col_v * 0.92, max_a))
	return ImageTexture.create_from_image(img)


static func smoothstep_f(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / maxf(edge1 - edge0, 0.0001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
