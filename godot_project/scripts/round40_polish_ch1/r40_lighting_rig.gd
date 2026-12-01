extends R39LightingRig
class_name R40LightingRig

## Round 40 Chapter 1 Continental & Old Windmill Horizon Rig.
## - Preserves R39's South-only ocean and vast green continental plains backdrop.
## - Guarantees distant west `OuterRollingHill_*` and `MountainPeak360_*` stay
##   strictly outside `x < -385.0` (pushing west corridor hills past `-415..-485m`
##   so hill skirts never overlap `D1 西境古磨坊风脉遗迹` at `x = -242..-336m`),
##   and filters stray outer wheat across the extended West Mill plateau.

const R40_WEST_CLEARANCE_MAX_X: float = -385.0

var _r40_pushed_west_hills: int = 0
var _r40_closest_west_hill_x: float = -9999.0
var _r40_filtered_mill_wheat: int = 0


func _reposition_northern_outer_hills() -> void:
	super._reposition_northern_outer_hills()
	if _backdrop_root == null or not is_instance_valid(_backdrop_root):
		return

	_r40_pushed_west_hills = 0
	_r40_closest_west_hill_x = -9999.0

	for ch: Node in _backdrop_root.get_children():
		if not (ch is Node3D):
			continue
		var nm: String = String(ch.name)
		if not (nm.begins_with("OuterRollingHill_") or nm.begins_with("MountainPeak360_")):
			continue
		var hn: Node3D = ch as Node3D
		var p: Vector3 = hn.position
		if p.z > 140.0 and absf(p.x) < 310.0:
			continue

		var is_peak: bool = nm.begins_with("MountainPeak360_")
		if p.x < -65.0 and p.z > -220.0 and p.z < 140.0:
			var min_wx: float = -485.0 if is_peak else -418.0
			if p.x > min_wx or p.x > R40_WEST_CLEARANCE_MAX_X:
				p.x = min_wx - float(_r40_pushed_west_hills % 4) * 18.0
				p.y = maxf(p.y, _continental_y(p.x, p.z) - 2.4)
				hn.position = p
				_r40_pushed_west_hills += 1
			if p.x > _r40_closest_west_hill_x:
				_r40_closest_west_hill_x = p.x


func _filter_outer_wheat_instances() -> void:
	super._filter_outer_wheat_instances()
	_r40_filtered_mill_wheat = 0
	if _wheat_mmi == null or not is_instance_valid(_wheat_mmi) or not _wheat_mmi.visible:
		return
	var old_mm: MultiMesh = _wheat_mmi.multimesh
	if old_mm == null or old_mm.instance_count <= 0:
		return

	var kept: Array[Transform3D] = []
	for i: int in range(old_mm.instance_count):
		var xf: Transform3D = old_mm.get_instance_transform(i)
		var o: Vector3 = xf.origin
		if o.x <= -238.0 and o.x >= -365.0 and absf(o.z) <= 48.0:
			_r40_filtered_mill_wheat += 1
			continue
		kept.append(xf)

	if _r40_filtered_mill_wheat == 0:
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
	summary["r40_pushed_west_hills"] = _r40_pushed_west_hills
	summary["r40_closest_west_hill_x"] = snappedf(_r40_closest_west_hill_x, 0.1)
	summary["r40_west_mill_clearance_ok"] = (_r40_closest_west_hill_x < R40_WEST_CLEARANCE_MAX_X)
	summary["r40_filtered_mill_wheat"] = _r40_filtered_mill_wheat
	return summary
