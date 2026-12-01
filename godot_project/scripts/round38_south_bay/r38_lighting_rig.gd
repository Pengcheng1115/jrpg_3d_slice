extends R37LightingRig
class_name R38LightingRig

## Round 38 Phase 3 South Bay Archipelago Lighting Rig.
## - Preserves 100% of R34/R36/R37 golden-hour lighting, northern hill/peak clearance,
##   seamless 360-deg ocean (`OuterSea_Horizon360` at Y=-0.70m), and battle cinema tinting.
## - Pushes southern `CoastalIsland_0..5` (`p.z > 100, |p.x| < 220`) out to r = 460..530m
##   and southern `MountainPeak360_*` (`p.z > 110, |p.x| < 310`) out to r = 680..750m so
##   ZERO decorative island or mountain skirts ever intersect playable South Bay Archipelago
##   Zones S1..S4 (`z = +125..+318m, x = -96..+96m`).
## - Tunes `fog_depth_end = 1040.0` so both the +26m Cloudcliff lookback and South Bay
##   Lighthouse / Fishing Village vistas toward Windbell City remain crisp and luminous.

var _r38_repositioned_south_islands: int = 0
var _r38_repositioned_south_peaks: int = 0


func _configure_golden_hour_lighting() -> void:
	super._configure_golden_hour_lighting()
	if env != null:
		env.fog_depth_begin = 235.0
		env.fog_depth_end = 1040.0
		_base_fog_energy = env.fog_light_energy


func _reposition_northern_outer_hills() -> void:
	super._reposition_northern_outer_hills()
	_reposition_southern_sea_backdrop()


func _reposition_southern_sea_backdrop() -> void:
	if _backdrop_root == null or not is_instance_valid(_backdrop_root):
		return
	_r38_repositioned_south_islands = 0
	_r38_repositioned_south_peaks = 0
	for ch: Node in _backdrop_root.get_children():
		if not (ch is Node3D):
			continue
		var hn: Node3D = ch as Node3D
		var nm: String = String(ch.name)
		var p: Vector3 = hn.position
		if nm.begins_with("CoastalIsland_"):
			if p.z > 100.0 and absf(p.x) < 225.0:
				var idir: Vector2 = Vector2(p.x, p.z)
				if idir.length_squared() < 0.0001:
					idir = Vector2(0.0, 1.0)
				else:
					idir = idir.normalized()
				var target_r: float = 495.0 if absf(p.x) < 90.0 else (465.0 + float(_r38_repositioned_south_islands % 3) * 20.0)
				var nx: float = idir.x * target_r
				var nz: float = idir.y * target_r
				if absf(nx) < 175.0 and nz < 430.0:
					nz = 430.0 + float(_r38_repositioned_south_islands % 3) * 18.0
				hn.position = Vector3(nx, p.y, nz)
				_r38_repositioned_south_islands += 1
		elif nm.begins_with("MountainPeak360_"):
			if p.z > 110.0 and absf(p.x) < 310.0:
				var pdir: Vector2 = Vector2(p.x, p.z)
				if pdir.length_squared() < 0.0001:
					pdir = Vector2(0.0, 1.0)
				else:
					pdir = pdir.normalized()
				var pk_r: float = 720.0 if absf(p.x) < 100.0 else (685.0 + float(_r38_repositioned_south_peaks % 3) * 20.0)
				var pnx: float = pdir.x * pk_r
				var pnz: float = pdir.y * pk_r
				if absf(pnx) < 230.0 and pnz < 580.0:
					pnz = 580.0 + float(_r38_repositioned_south_peaks % 3) * 22.0
				hn.position = Vector3(pnx, p.y, pnz)
				_r38_repositioned_south_peaks += 1


func get_lighting_summary() -> Dictionary:
	var summary: Dictionary = super.get_lighting_summary()
	summary["r38_south_islands_repositioned"] = _r38_repositioned_south_islands
	summary["r38_south_peaks_repositioned"] = _r38_repositioned_south_peaks
	return summary
