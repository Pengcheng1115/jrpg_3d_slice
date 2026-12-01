extends R30LightingRig
class_name R34LightingRig

## Round 34 Golden-Hour Lighting Rig & Outskirts Horizon Clearance.
## - Preserves R30 golden-hour key/fill/bounce lighting, 360-deg sea ring, islands,
##   circling gulls, and god-rays.
## - Repositions northern `OuterRollingHill_*` nodes (`z < -115` and `abs(x) < 165`)
##   outward to `r = 355..405m` and skips outer wheat instances inside the playable
##   North Outskirts footprint (`z in [-305..-140]`, `abs(x) < 120`) so ZERO
##   decorative hills or stray outer wheat clip into the North Outskirts.
## - Tunes `fog_depth_begin = 190.0`, `fog_depth_end = 780.0` for crystal-clear
##   long vistas from North Outskirts Vista Overlook (`z = -158`) back across the
##   Cross-Sea Bridge to Windbell City (`z = 0..+100`).

var _repositioned_north_hills: int = 0
var _filtered_outer_wheat_count: int = 0


func _configure_golden_hour_lighting() -> void:
	super._configure_golden_hour_lighting()
	if env != null:
		env.fog_depth_begin = 190.0
		env.fog_depth_end = 780.0


func _build_horizon_backdrop(mats_obj: Object) -> void:
	if _backdrop_root != null and is_instance_valid(_backdrop_root):
		return
	super._build_horizon_backdrop(mats_obj)
	_reposition_northern_outer_hills()
	_filter_outer_wheat_instances()


func _reposition_northern_outer_hills() -> void:
	if _backdrop_root == null or not is_instance_valid(_backdrop_root):
		return
	_repositioned_north_hills = 0
	for ch: Node in _backdrop_root.get_children():
		if not (ch is Node3D):
			continue
		if not ch.name.begins_with("OuterRollingHill_"):
			continue
		var hn: Node3D = ch as Node3D
		var p: Vector3 = hn.position
		if p.z < -115.0 and absf(p.x) < 165.0:
			var dir_xz: Vector2 = Vector2(p.x, p.z)
			if dir_xz.length_squared() < 0.0001:
				dir_xz = Vector2(0.0, -1.0)
			else:
				dir_xz = dir_xz.normalized()
			var target_r: float = 395.0 if absf(p.x) < 35.0 else (365.0 + float(_repositioned_north_hills % 2) * 10.0)
			target_r = clampf(target_r, 355.0, 405.0)
			hn.position = Vector3(dir_xz.x * target_r, p.y, dir_xz.y * target_r)
			_repositioned_north_hills += 1


func _filter_outer_wheat_instances() -> void:
	_filtered_outer_wheat_count = 0
	if _wheat_mmi == null or not is_instance_valid(_wheat_mmi):
		return
	var old_mm: MultiMesh = _wheat_mmi.multimesh
	if old_mm == null or old_mm.instance_count <= 0:
		return

	var kept: Array[Transform3D] = []
	for i: int in range(old_mm.instance_count):
		var xf: Transform3D = old_mm.get_instance_transform(i)
		var o: Vector3 = xf.origin
		if o.z >= -305.0 and o.z <= -140.0 and absf(o.x) < 120.0:
			_filtered_outer_wheat_count += 1
			continue
		kept.append(xf)

	if _filtered_outer_wheat_count == 0:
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
	summary["north_hills_repositioned"] = _repositioned_north_hills
	summary["outer_wheat_filtered"] = _filtered_outer_wheat_count
	return summary
