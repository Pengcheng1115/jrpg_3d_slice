extends Node3D
class_name GrassFieldManager

const GRASS_SHADER_PATH := "res://shaders/jrpg_grass_multimesh.gdshader"
const CHUNK_GRID := 4 # 4x4 spatial chunks for automatic camera frustum culling

var _grass_mat: ShaderMaterial = null
var _chunks: Array[MultiMeshInstance3D] = []
var _tracked_actors: Array[Node3D] = []


## Builds spatial MultiMesh grass chunks across all grass-eligible areas.
## bounds_half: half-extent in X/Z (e.g. 46m for town, 38m for battle).
## spacing: grid spacing in meters (smaller = denser grass).
func populate_grass(
	scene_mode: int,
	textures: Dictionary,
	splat_tex: ImageTexture,
	building_pads: Array[Dictionary],
	exclusions: Array[Dictionary],
	bounds_half: float = 42.0,
	spacing: float = 0.56,
	blade_scale: float = 1.0
) -> int:
	for ch in _chunks:
		if is_instance_valid(ch):
			ch.queue_free()
	_chunks.clear()

	var sh := ResourceLoader.load(GRASS_SHADER_PATH) as Shader
	_grass_mat = ShaderMaterial.new()
	_grass_mat.shader = sh
	_grass_mat.set_shader_parameter("tex_grass", textures["grass"])
	_grass_mat.set_shader_parameter("tex_flower", textures["flower"])
	_grass_mat.set_shader_parameter("splat_map", splat_tex)
	_grass_mat.set_shader_parameter("world_span", TerrainBuilder.MAP_SPAN)
	_grass_mat.set_shader_parameter("tip_tint", Color("#8CD858"))
	_grass_mat.set_shader_parameter("wind_strength", 0.14)
	_grass_mat.set_shader_parameter("wind_speed", 1.95)
	_grass_mat.set_shader_parameter("crush_radius", 1.15)
	_grass_mat.set_shader_parameter("fade_start", 26.0)
	_grass_mat.set_shader_parameter("fade_end", 36.0)

	var tuft_mesh := _create_grass_tuft_mesh()
	var chunk_size := (bounds_half * 2.0) / float(CHUNK_GRID)
	var buckets: Array[Array] = []
	for _i in range(CHUNK_GRID * CHUNK_GRID):
		buckets.append([])

	var rng := RandomNumberGenerator.new()
	rng.seed = 20261118 + scene_mode * 777

	var step_count := int((bounds_half * 2.0) / spacing)
	for gz in range(step_count):
		for gx in range(step_count):
			var jx := rng.randf_range(-spacing * 0.42, spacing * 0.42)
			var jz := rng.randf_range(-spacing * 0.42, spacing * 0.42)
			var wx := -bounds_half + (float(gx) + 0.5) * spacing + jx
			var wz := -bounds_half + (float(gz) + 0.5) * spacing + jz

			if not TerrainBuilder.is_grass_allowed(wx, wz, scene_mode, exclusions):
				continue

			# Slightly denser grass in playable foreground / around close-up zones, natural falloff at far edges
			var dist_r := Vector2(wx, wz).length()
			if dist_r > bounds_half * 0.90 and rng.randf() > 0.55:
				continue

			var wy := TerrainBuilder.get_height_at(wx, wz, scene_mode, building_pads)
			var yaw := rng.randf_range(0.0, TAU)
			var sc_xz := rng.randf_range(0.85, 1.32) * blade_scale
			var sc_y := rng.randf_range(0.78, 1.36) * blade_scale

			var basis := Basis(Vector3.UP, yaw).scaled(Vector3(sc_xz, sc_y, sc_xz))
			var xf := Transform3D(basis, Vector3(wx, wy, wz))

			var cx_idx := clampi(int((wx + bounds_half) / chunk_size), 0, CHUNK_GRID - 1)
			var cz_idx := clampi(int((wz + bounds_half) / chunk_size), 0, CHUNK_GRID - 1)
			buckets[cz_idx * CHUNK_GRID + cx_idx].append(xf)

	var total_tufts := 0
	for b_idx in range(buckets.size()):
		var list: Array = buckets[b_idx]
		if list.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = tuft_mesh
		mm.instance_count = list.size()
		for i in range(list.size()):
			mm.set_instance_transform(i, list[i])

		var mmi := MultiMeshInstance3D.new()
		mmi.name = "GrassChunk_%d" % b_idx
		mmi.multimesh = mm
		mmi.material_override = _grass_mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		_chunks.append(mmi)
		total_tufts += list.size()

	return total_tufts


func set_tracked_actors(actors: Array[Node3D]) -> void:
	_tracked_actors = actors
	_push_actor_positions()


func _process(_delta: float) -> void:
	_push_actor_positions()


func _push_actor_positions() -> void:
	if _grass_mat == null:
		return
	var packed: Array[Vector3] = []
	for act in _tracked_actors:
		if is_instance_valid(act):
			packed.append(act.global_position)
			if packed.size() >= 12:
				break
	_grass_mat.set_shader_parameter("player_pos_count", packed.size())
	if not packed.is_empty():
		while packed.size() < 12:
			packed.append(Vector3(9999.0, -9999.0, 9999.0))
		_grass_mat.set_shader_parameter("player_positions", packed)


## Creates a 5-blade crossed curved grass tuft ArrayMesh (15 triangles, vertex COLOR.r = height t 0..1).
func _create_grass_tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var blade_specs := [
		{"ang": 0.00, "r": 0.03, "h": 0.36, "w": 0.052, "bend": 0.08},
		{"ang": 1.05, "r": 0.08, "h": 0.27, "w": 0.046, "bend": 0.09},
		{"ang": 2.09, "r": 0.05, "h": 0.40, "w": 0.055, "bend": 0.11},
		{"ang": 3.14, "r": 0.10, "h": 0.23, "w": 0.044, "bend": 0.07},
		{"ang": 4.19, "r": 0.06, "h": 0.33, "w": 0.050, "bend": 0.10},
		{"ang": 5.24, "r": 0.09, "h": 0.29, "w": 0.048, "bend": 0.08},
	]
	for spec in blade_specs:
		var ang: float = spec["ang"]
		var offset_r: float = spec["r"]
		var ox := cos(ang) * offset_r
		var oz := sin(ang) * offset_r
		var rot := ang + 0.65
		var dir_x := cos(rot)
		var dir_z := sin(rot)
		var bend_x: float = -dir_z * float(spec["bend"])
		var bend_z: float = dir_x * float(spec["bend"])

		var w0: float = spec["w"]
		var w1 := w0 * 0.60
		var h2: float = spec["h"]
		var h1 := h2 * 0.54

		var p0_l := Vector3(ox - dir_x * w0, -0.02, oz - dir_z * w0)
		var p0_r := Vector3(ox + dir_x * w0, -0.02, oz + dir_z * w0)
		var p1_l := Vector3(ox - dir_x * w1 + bend_x * 0.4, h1, oz - dir_z * w1 + bend_z * 0.4)
		var p1_r := Vector3(ox + dir_x * w1 + bend_x * 0.4, h1, oz + dir_z * w1 + bend_z * 0.4)
		var p2_tip := Vector3(ox + bend_x * 1.18, h2, oz + bend_z * 1.18)

		var n := Vector3(0.0, 1.0, 0.0)
		_add_tri(st, p0_l, p0_r, p1_r, Color(0.0, 0, 0, 1), Color(0.0, 0, 0, 1), Color(0.55, 0, 0, 1), n)
		_add_tri(st, p0_l, p1_r, p1_l, Color(0.0, 0, 0, 1), Color(0.55, 0, 0, 1), Color(0.55, 0, 0, 1), n)
		_add_tri(st, p1_l, p1_r, p2_tip, Color(0.55, 0, 0, 1), Color(0.55, 0, 0, 1), Color(1.0, 0, 0, 1), n)

	return st.commit()


func _add_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color, n: Vector3) -> void:
	st.set_normal(n)
	st.set_color(ca)
	st.add_vertex(a)
	st.set_normal(n)
	st.set_color(cb)
	st.add_vertex(b)
	st.set_normal(n)
	st.set_color(cc)
	st.add_vertex(c)
