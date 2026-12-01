extends R36LightingRig
class_name R37LightingRig

## Round 37 Windchime Emerald Valley & Cloudcliff Highlands Lighting Rig.
## - Preserves R34/R36 golden-hour key/fill/bounce lighting, battle/cinema atmosphere
##   controls, sea ring, islands, and horizon clearance.
## - Pushes northern `OuterRollingHill_*` and `MountainPeak360_*` backdrop meshes out
##   to `z <= -580..-735m` (flanks `|x| >= 220m`) so ZERO decorative hills or massive
##   alpine mountain skirts intersect Zones 6..9 (`z = -290..-462m`, `x = -92..+92m`).
## - Tunes `fog_depth_end = 960.0` so vistas from Cloudcliff Altar (`+26m, z=-448`)
##   northward to Alpine peaks and southward across Emerald Valley & Windbell City shine.

var _r37_repositioned_north_hills: int = 0
var _r37_repositioned_north_peaks: int = 0
var _r37_filtered_outer_wheat_count: int = 0


func _configure_golden_hour_lighting() -> void:
	super._configure_golden_hour_lighting()
	if env != null:
		env.fog_depth_begin = 220.0
		env.fog_depth_end = 960.0
		_base_fog_energy = env.fog_light_energy


func _reposition_northern_outer_hills() -> void:
	if _backdrop_root == null or not is_instance_valid(_backdrop_root):
		return
	_r37_repositioned_north_hills = 0
	_r37_repositioned_north_peaks = 0
	for ch: Node in _backdrop_root.get_children():
		if not (ch is Node3D):
			continue
		var hn: Node3D = ch as Node3D
		var nm: String = String(ch.name)
		var p: Vector3 = hn.position
		if nm.begins_with("OuterRollingHill_"):
			if p.z < -95.0 and absf(p.x) < 250.0:
				var dir_xz: Vector2 = Vector2(p.x, p.z)
				if dir_xz.length_squared() < 0.0001:
					dir_xz = Vector2(0.0, -1.0)
				else:
					dir_xz = dir_xz.normalized()
				var target_r: float = 595.0 if absf(p.x) < 60.0 else (570.0 + float(_r37_repositioned_north_hills % 3) * 16.0)
				var nx: float = dir_xz.x * target_r
				var nz: float = dir_xz.y * target_r
				if absf(nx) < 175.0 and nz > -540.0:
					nz = -540.0 - float(_r37_repositioned_north_hills % 4) * 10.0
				hn.position = Vector3(nx, maxf(p.y, 1.5), nz)
				_r37_repositioned_north_hills += 1
		elif nm.begins_with("MountainPeak360_"):
			# `mountain_alpine_*.glb` at scale ~1.98 has half-extent ~130m in X/Z!
			# Push every northern peak (`p.z < -80, |x| < 285`) past r = 710..750m (`nz <= -620m`)
			# so ZERO mountain skirts clip Zones 6..9 (`[-110..+110] x [-495..-135]`) and instead
			# crown the northern skyline beyond the open +26m Cloudcliff Windbell Arch!
			if p.z < -80.0 and absf(p.x) < 285.0:
				var pk_dir: Vector2 = Vector2(p.x, p.z)
				if pk_dir.length_squared() < 0.0001:
					pk_dir = Vector2(0.0, -1.0)
				else:
					pk_dir = pk_dir.normalized()
				var pk_r: float = 735.0 if absf(p.x) < 90.0 else (705.0 + float(_r37_repositioned_north_peaks % 3) * 18.0)
				var pnx: float = pk_dir.x * pk_r
				var pnz: float = pk_dir.y * pk_r
				if absf(pnx) < 235.0 and pnz > -620.0:
					pnz = -620.0 - float(_r37_repositioned_north_peaks % 3) * 18.0
				hn.position = Vector3(pnx, maxf(p.y, 3.0), pnz)
				_r37_repositioned_north_peaks += 1
	_repositioned_north_hills = _r37_repositioned_north_hills


func _filter_outer_wheat_instances() -> void:
	_r37_filtered_outer_wheat_count = 0
	if _wheat_mmi == null or not is_instance_valid(_wheat_mmi):
		return
	var old_mm: MultiMesh = _wheat_mmi.multimesh
	if old_mm == null or old_mm.instance_count <= 0:
		return

	var kept: Array[Transform3D] = []
	for i: int in range(old_mm.instance_count):
		var xf: Transform3D = old_mm.get_instance_transform(i)
		var o: Vector3 = xf.origin
		if o.z >= -472.0 and o.z <= -140.0 and absf(o.x) < 120.0:
			_r37_filtered_outer_wheat_count += 1
			continue
		kept.append(xf)

	_filtered_outer_wheat_count = _r37_filtered_outer_wheat_count
	if _r37_filtered_outer_wheat_count == 0:
		return
	if kept.is_empty():
		_wheat_mmi.visible = false
		return

	var new_mm: MultiMesh = MultiMesh.new()
	new_mm.transform_format = MultiMesh.TRANSFORM_3D
	new_mm.instance_count = kept.size()
	new_mm.mesh = old_mm.mesh
	for idx: int in range(kept.size()):
		new_mm.set_instance_transform(idx, kept[idx])
	_wheat_mmi.multimesh = new_mm


func get_lighting_summary() -> Dictionary:
	var summary: Dictionary = super.get_lighting_summary()
	summary["r37_north_hills_repositioned"] = _r37_repositioned_north_hills
	summary["r37_north_peaks_repositioned"] = _r37_repositioned_north_peaks
	summary["r37_outer_wheat_filtered"] = _r37_filtered_outer_wheat_count
	summary["fog_depth_end"] = snappedf(env.fog_depth_end, 0.1) if env != null else 0.0
	return summary
