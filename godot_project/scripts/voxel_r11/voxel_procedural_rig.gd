extends Node
class_name VoxelProceduralRig

## Round 19 Modular Voxel Procedural Rig
## Drives hierarchical Part_* voxel nodes with:
##   1) Analytic 2-bone IK solver (`solve_two_bone_ik`) for knees, elbows, and quadruped wolf legs
##   2) Distance-driven stride phase (advances ONLY with horizontal distance `ds`, NEVER elapsed time)
##   3) World-space planted foot locking (PLANTED vs SWINGING) with ground raycast clamping & teleport reset (> 1.0m)
##   4) 5 core states (idle, walk, run, jump, glide) + wolf quadruped trot + slime elastic bounce + battle oneshots

enum MotionState { IDLE, WALK, RUN, JUMP, GLIDE, ATTACK, CAST, HIT, VICTORY }
enum FootState { PLANTED, SWINGING }

const FOOT_LABELS_BIPED: Array[String] = ["leg_l", "leg_r"]
const FOOT_LABELS_QUAD: Array[String] = ["leg_fl", "leg_fr", "leg_bl", "leg_br"]

var model_root: Node3D = null
var rig_type: String = "humanoid" # "humanoid" | "quadruped" | "slime"
var archetype: String = "aren"
var rig_meta: Dictionary = {}

# Part references
var part_torso: Node3D = null
var part_head: Node3D = null
var part_tail: Node3D = null
var part_weapon_l: Node3D = null
var part_weapon_r: Node3D = null

var part_upper_arm_l: Node3D = null
var part_lower_arm_l: Node3D = null
var part_upper_arm_r: Node3D = null
var part_lower_arm_r: Node3D = null

var leg_chains: Array[Dictionary] = []
var arm_chains: Dictionary = {}

# Rest transforms cached by node name
var _rest_pos: Dictionary = {}
var _rest_basis: Dictionary = {}

# Stride & world-space foot-locking state
var _motion_state: int = MotionState.IDLE
var _initialized: bool = false
var _prev_world_origin: Vector3 = Vector3.ZERO
var _stride_phase: float = 0.0
var _total_distance_m: float = 0.0
var _idle_time: float = 0.0
var _idle_settle_timer: float = 0.0

var _walk_stride_len: float = 1.00
var _run_stride_len: float = 1.12
var _walk_step_height: float = 0.13
var _run_step_height: float = 0.20
var _stance_half_width: float = 0.12
var _rest_hip_y: float = 0.52

var _foot_state: Array[int] = []
var _foot_world: Array[Vector3] = []
var _foot_swing_start: Array[Vector3] = []
var _foot_prev_swing: Array[bool] = []
var _foot_knee_deg: Array[float] = []

var _elbow_l_deg: float = 18.0
var _elbow_r_deg: float = 22.0
var _torso_offset_y: float = 0.0

# Glider handlebar targets in model_root local space (+X left, -X right)
var _glider_left_local: Vector3 = Vector3(0.36, 1.2539, 0.3065)
var _glider_right_local: Vector3 = Vector3(-0.36, 1.2539, 0.3065)

# Optional battle/action oneshot override
var _oneshot_active: bool = false
var _oneshot_kind: int = MotionState.IDLE
var _oneshot_elapsed: float = 0.0
var _oneshot_duration: float = 0.45

# Optional ground sampler Callable(world_xz: Vector3, fallback_y: float) -> float
var _ground_sampler: Callable = Callable()


static func solve_two_bone_ik(
	root_pos: Vector3,
	target_pos: Vector3,
	len_upper: float,
	len_lower: float,
	pole_dir: Vector3
) -> Dictionary:
	"""Analytic 2-bone IK solver using the Law of Cosines.
	Returns joint_pos (knee/elbow), end_pos (clamped reachable wrist/ankle),
	unit limb directions, bend_normal, and flexion angle in degrees."""
	var lu := maxf(0.02, len_upper)
	var ll := maxf(0.02, len_lower)
	var diff := target_pos - root_pos
	var raw_dist := diff.length()
	var dir_to_target := diff / raw_dist if raw_dist > 1e-5 else Vector3.DOWN

	var min_reach := maxf(0.02, absf(lu - ll) + 0.012)
	var max_reach := maxf(min_reach + 0.01, (lu + ll) * 0.996)
	var dist := clampf(raw_dist, min_reach, max_reach)
	var end_pos := root_pos + dir_to_target * dist

	var pole_proj := pole_dir - dir_to_target * pole_dir.dot(dir_to_target)
	if pole_proj.length_squared() < 1e-6:
		pole_proj = dir_to_target.cross(Vector3.RIGHT)
		if pole_proj.length_squared() < 1e-6:
			pole_proj = dir_to_target.cross(Vector3.FORWARD)
	var bend_normal := pole_proj.normalized()

	var cos_alpha := clampf((lu * lu + dist * dist - ll * ll) / (2.0 * lu * dist), -1.0, 1.0)
	var sin_alpha := sqrt(maxf(0.0, 1.0 - cos_alpha * cos_alpha))

	var joint_pos := root_pos + dir_to_target * (lu * cos_alpha) + bend_normal * (lu * sin_alpha)
	var upper_dir := (joint_pos - root_pos).normalized()
	var lower_dir := (end_pos - joint_pos).normalized()
	var bend_deg := rad_to_deg(upper_dir.angle_to(lower_dir))

	return {
		"joint_pos": joint_pos,
		"end_pos": end_pos,
		"upper_dir": upper_dir,
		"lower_dir": lower_dir,
		"bend_normal": bend_normal,
		"cos_knee": clampf(upper_dir.dot(lower_dir), -1.0, 1.0),
		"bend_angle_deg": bend_deg,
	}


func setup(p_model_root: Node3D, p_rig_meta: Dictionary = {}, p_ground_sampler: Callable = Callable()) -> bool:
	model_root = p_model_root
	rig_meta = p_rig_meta.duplicate(true)
	_ground_sampler = p_ground_sampler
	if model_root == null:
		return false

	var parts_map := _collect_parts_recursive(model_root)
	part_torso = parts_map.get("Part_torso", null) as Node3D
	if part_torso == null:
		return false

	part_head = parts_map.get("Part_head", null) as Node3D
	part_tail = parts_map.get("Part_tail", null) as Node3D
	part_weapon_l = parts_map.get("Part_weapon_l", null) as Node3D
	part_weapon_r = parts_map.get("Part_weapon_r", null) as Node3D

	part_upper_arm_l = parts_map.get("Part_upper_arm_l", null) as Node3D
	part_lower_arm_l = parts_map.get("Part_lower_arm_l", null) as Node3D
	part_upper_arm_r = parts_map.get("Part_upper_arm_r", null) as Node3D
	part_lower_arm_r = parts_map.get("Part_lower_arm_r", null) as Node3D

	_rest_pos.clear()
	_rest_basis.clear()
	for pname in parts_map.keys():
		var nd := parts_map[pname] as Node3D
		_rest_pos[pname] = nd.position
		_rest_basis[pname] = nd.transform.basis

	archetype = str(rig_meta.get("archetype", archetype))
	if rig_meta.has("rig_type"):
		rig_type = str(rig_meta.get("rig_type"))
	elif parts_map.has("Part_upper_leg_fl"):
		rig_type = "quadruped"
	elif parts_map.has("Part_upper_leg_l"):
		rig_type = "humanoid"
	else:
		rig_type = "slime"

	var ik_meta: Dictionary = rig_meta.get("ik_chains", {}) as Dictionary
	var stride_meta: Dictionary = rig_meta.get("stride", {}) as Dictionary

	if rig_type == "quadruped":
		_walk_stride_len = float(stride_meta.get("step_length_m", 0.72))
		_run_stride_len = float(stride_meta.get("run_step_length_m", 0.96))
		_walk_step_height = float(stride_meta.get("step_height_m", 0.14))
		_run_step_height = float(stride_meta.get("run_step_height_m", 0.22))
		_stance_half_width = float(stride_meta.get("stance_half_width_m", 0.14))
		_rest_hip_y = float(stride_meta.get("rest_hip_y_m", 0.48))
		_build_quadruped_chains(parts_map, ik_meta)
	elif rig_type == "slime":
		_walk_stride_len = float(stride_meta.get("step_length_m", 0.64))
		_run_stride_len = float(stride_meta.get("run_step_length_m", 0.80))
		_walk_step_height = float(stride_meta.get("step_height_m", 0.16))
		_run_step_height = float(stride_meta.get("run_step_height_m", 0.24))
		leg_chains.clear()
	else:
		_walk_stride_len = float(stride_meta.get("step_length_m", 0.96))
		_run_stride_len = float(stride_meta.get("run_step_length_m", 1.16))
		# Notice: modular_voxel_builder exports step_length_m (~0.52m half-step or full stride); ensure full 2-step stride >= 0.85m
		if _walk_stride_len < 0.72:
			_walk_stride_len *= 1.85
		if _run_stride_len < 0.90:
			_run_stride_len *= 1.65
		_walk_step_height = float(stride_meta.get("step_height_m", 0.13))
		_run_step_height = float(stride_meta.get("run_step_height_m", 0.20))
		_stance_half_width = float(stride_meta.get("stance_half_width_m", 0.12))
		_rest_hip_y = float(stride_meta.get("rest_hip_y_m", 0.52))
		_build_humanoid_chains(parts_map, ik_meta)

	var grip_meta: Dictionary = rig_meta.get("glider_grip", {}) as Dictionary
	var targets: Array = grip_meta.get("hand_targets_local", []) as Array
	if targets.size() >= 2:
		var t0: Array = targets[0] as Array
		var t1: Array = targets[1] as Array
		if t0.size() >= 3 and t1.size() >= 3:
			# Right hand target (-X) and Left hand target (+X)
			_glider_right_local = Vector3(float(t0[0]), float(t0[1]), float(t0[2]))
			_glider_left_local = Vector3(float(t1[0]), float(t1[1]), float(t1[2]))
			if _glider_left_local.x < _glider_right_local.x:
				var tmp := _glider_left_local
				_glider_left_local = _glider_right_local
				_glider_right_local = tmp

	_init_foot_arrays()
	_initialized = false
	return true


func _collect_parts_recursive(root: Node) -> Dictionary:
	var found := {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		if cur is Node3D and str(cur.name).begins_with("Part_"):
			found[str(cur.name)] = cur
		for ch in cur.get_children():
			stack.append(ch)
	return found


func _build_humanoid_chains(parts_map: Dictionary, ik_meta: Dictionary) -> void:
	leg_chains.clear()
	for side_idx in range(2):
		var key := FOOT_LABELS_BIPED[side_idx]
		var sfx := "l" if side_idx == 0 else "r"
		var up := parts_map.get("Part_upper_leg_" + sfx, null) as Node3D
		var lo := parts_map.get("Part_lower_leg_" + sfx, null) as Node3D
		if up == null or lo == null:
			continue
		var cmeta: Dictionary = ik_meta.get(key, {}) as Dictionary
		var lu := float(cmeta.get("upper_len_m", lo.position.length()))
		var rest_foot_y := absf(part_torso.position.y + up.position.y + lo.position.y)
		var ll := float(cmeta.get("lower_len_m", maxf(0.16, rest_foot_y)))
		var sign_x := 1.0 if side_idx == 0 else -1.0
		var rest_offset := Vector3(up.position.x, 0.0, up.position.z)
		if rest_offset.length_squared() < 1e-5:
			rest_offset = Vector3(sign_x * _stance_half_width, 0.0, 0.0)
		leg_chains.append({
			"key": key,
			"upper": up,
			"lower": lo,
			"len_upper": lu,
			"len_lower": ll,
			"pole_local": Vector3(sign_x * 0.08, 0.0, 1.0).normalized(),
			"rest_offset_local": rest_offset,
			"phase_offset": 0.0 if side_idx == 0 else 0.5,
			"duty": 0.50,
		})

	arm_chains.clear()
	for side_idx in range(2):
		var key := "arm_l" if side_idx == 0 else "arm_r"
		var sfx := "l" if side_idx == 0 else "r"
		var up := parts_map.get("Part_upper_arm_" + sfx, null) as Node3D
		var lo := parts_map.get("Part_lower_arm_" + sfx, null) as Node3D
		if up == null or lo == null:
			continue
		var cmeta: Dictionary = ik_meta.get(key, {}) as Dictionary
		var lu := float(cmeta.get("upper_len_m", lo.position.length()))
		var ll := float(cmeta.get("lower_len_m", maxf(0.16, lu)))
		arm_chains[key] = {
			"upper": up,
			"lower": lo,
			"len_upper": lu,
			"len_lower": ll,
			"side_sign": 1.0 if side_idx == 0 else -1.0,
		}


func _build_quadruped_chains(parts_map: Dictionary, ik_meta: Dictionary) -> void:
	leg_chains.clear()
	var quad_cfg := [
		{"key": "leg_fl", "sfx": "fl", "phase": 0.00, "pole": Vector3(0.0, 0.0, -1.0), "side": 1.0},
		{"key": "leg_fr", "sfx": "fr", "phase": 0.50, "pole": Vector3(0.0, 0.0, -1.0), "side": -1.0},
		{"key": "leg_bl", "sfx": "bl", "phase": 0.56, "pole": Vector3(0.0, 0.0, 1.0), "side": 1.0},
		{"key": "leg_br", "sfx": "br", "phase": 0.06, "pole": Vector3(0.0, 0.0, 1.0), "side": -1.0},
	]
	for q in quad_cfg:
		var key := str(q["key"])
		var sfx := str(q["sfx"])
		var up := parts_map.get("Part_upper_leg_" + sfx, null) as Node3D
		var lo := parts_map.get("Part_lower_leg_" + sfx, null) as Node3D
		if up == null or lo == null:
			continue
		var cmeta: Dictionary = ik_meta.get(key, {}) as Dictionary
		var lu := float(cmeta.get("upper_len_m", lo.position.length()))
		var rest_y := maxf(0.16, part_torso.position.y + up.position.y + lo.position.y)
		var ll := float(cmeta.get("lower_len_m", rest_y))
		var tip_arr: Array = cmeta.get("tip_local_m", []) as Array
		var paw_z := up.position.z + lo.position.z
		if tip_arr.size() >= 3:
			paw_z += float(tip_arr[2])
		leg_chains.append({
			"key": key,
			"upper": up,
			"lower": lo,
			"len_upper": lu,
			"len_lower": ll,
			"pole_local": (q["pole"] as Vector3).normalized(),
			"rest_offset_local": Vector3(up.position.x, 0.0, paw_z),
			"phase_offset": float(q["phase"]),
			"duty": 0.54,
		})


func _init_foot_arrays() -> void:
	var n := leg_chains.size()
	_foot_state.resize(n)
	_foot_world.resize(n)
	_foot_swing_start.resize(n)
	_foot_prev_swing.resize(n)
	_foot_knee_deg.resize(n)
	for i in range(n):
		_foot_state[i] = FootState.PLANTED
		_foot_world[i] = Vector3.ZERO
		_foot_swing_start[i] = Vector3.ZERO
		_foot_prev_swing[i] = false
		_foot_knee_deg[i] = 0.0


func set_motion_state(state_name: String, _vel: Vector3 = Vector3.ZERO, _is_grounded: bool = true) -> void:
	var key := state_name.to_lower()
	match key:
		"walk":
			_motion_state = MotionState.WALK
		"run":
			_motion_state = MotionState.RUN
		"jump":
			_motion_state = MotionState.JUMP
		"glide":
			_motion_state = MotionState.GLIDE
		"attack":
			_motion_state = MotionState.ATTACK
		"cast":
			_motion_state = MotionState.CAST
		"hit":
			_motion_state = MotionState.HIT
		"victory":
			_motion_state = MotionState.VICTORY
		_:
			_motion_state = MotionState.IDLE


func trigger_oneshot(action_name: String, duration_sec: float = 0.45) -> void:
	var key := action_name.to_lower()
	_oneshot_elapsed = 0.0
	_oneshot_duration = maxf(0.12, duration_sec)
	match key:
		"attack", "aren_attack", "aren_skill":
			_oneshot_kind = MotionState.ATTACK
			_oneshot_active = true
		"cast":
			_oneshot_kind = MotionState.CAST
			_oneshot_active = true
		"hit", "death":
			_oneshot_kind = MotionState.HIT
			_oneshot_active = true
		"victory", "aren_victory":
			_oneshot_kind = MotionState.VICTORY
			_oneshot_active = true
		_:
			_oneshot_active = false


func set_glider_targets_local(left_hand_local: Vector3, right_hand_local: Vector3) -> void:
	_glider_left_local = left_hand_local
	_glider_right_local = right_hand_local


func reset_foot_locks(world_origin: Vector3) -> void:
	if model_root == null:
		return
	var basis := model_root.global_transform.basis.orthonormalized()
	for i in range(leg_chains.size()):
		var chain := leg_chains[i]
		var roff: Vector3 = chain["rest_offset_local"] as Vector3
		var wpos := world_origin + basis * roff
		wpos.y = _sample_ground_y(wpos, world_origin.y)
		_foot_world[i] = wpos
		_foot_swing_start[i] = wpos
		_foot_state[i] = FootState.PLANTED
		_foot_prev_swing[i] = false
	_prev_world_origin = world_origin
	_initialized = true


func update_rig(
	delta: float,
	world_origin: Vector3,
	_world_forward_yaw: float = 0.0,
	velocity: Vector3 = Vector3.ZERO,
	is_grounded: bool = true
) -> void:
	if model_root == null or part_torso == null:
		return

	_idle_time += maxf(0.0, delta)
	if _oneshot_active:
		_oneshot_elapsed += maxf(0.0, delta)
		if _oneshot_elapsed >= _oneshot_duration:
			_oneshot_active = false

	var active_state := _oneshot_kind if _oneshot_active else _motion_state

	var disp := world_origin - _prev_world_origin
	var total_disp := disp.length()
	var horiz_disp := Vector2(disp.x, disp.z)
	var ds := horiz_disp.length()

	# Teleport reset (> 1.0m) or initial placement
	if not _initialized or total_disp > 1.0:
		reset_foot_locks(world_origin)
		ds = 0.0
		disp = Vector3.ZERO

	# Distance-driven stride phase: advances STRICTLY with horizontal distance ds, NEVER elapsed time!
	if ds > 0.0001 and active_state in [MotionState.WALK, MotionState.RUN] and is_grounded:
		var cycle_len := _run_stride_len if active_state == MotionState.RUN else _walk_stride_len
		_stride_phase = fposmod(_stride_phase + ds / maxf(0.25, cycle_len), 1.0)
		_total_distance_m += ds

	_prev_world_origin = world_origin

	if rig_type == "slime":
		_update_slime(active_state, ds, velocity)
		return

	if rig_type == "quadruped":
		_update_quadruped(delta, active_state, world_origin, disp, ds, is_grounded)
		return

	_update_humanoid(delta, active_state, world_origin, disp, ds, velocity, is_grounded)


func _sample_ground_y(world_pt: Vector3, fallback_y: float) -> float:
	if _ground_sampler.is_valid():
		var sampled := float(_ground_sampler.call(world_pt, fallback_y))
		return clampf(sampled, fallback_y - 0.45, fallback_y + 0.45)
	return fallback_y


func _set_part_euler(part: Node3D, deg_xyz: Vector3) -> void:
	if part == null:
		return
	var rb: Basis = _rest_basis.get(str(part.name), Basis.IDENTITY) as Basis
	var rot := Basis.from_euler(Vector3(deg_to_rad(deg_xyz.x), deg_to_rad(deg_xyz.y), deg_to_rad(deg_xyz.z)), EULER_ORDER_YXZ)
	part.transform.basis = rb * rot


func _apply_two_bone_chain_in_model_space(
	upper_node: Node3D,
	lower_node: Node3D,
	upper_parent_basis_model: Basis,
	root_pos_model: Vector3,
	target_pos_model: Vector3,
	len_upper: float,
	len_lower: float,
	pole_dir_model: Vector3,
	z_points_along_pole: bool
) -> float:
	var ik := solve_two_bone_ik(root_pos_model, target_pos_model, len_upper, len_lower, pole_dir_model)
	var upper_dir := (ik["upper_dir"] as Vector3).normalized()
	var lower_dir := (ik["lower_dir"] as Vector3).normalized()
	var bend_n := (ik["bend_normal"] as Vector3).normalized()

	var y_u := -upper_dir
	var z_hint := bend_n if z_points_along_pole else -bend_n
	var x_axis := y_u.cross(z_hint)
	if x_axis.length_squared() < 1e-6:
		x_axis = Vector3.RIGHT
	else:
		x_axis = x_axis.normalized()
	var z_u := x_axis.cross(y_u).normalized()
	var upper_basis_model := Basis(x_axis, y_u, z_u).orthonormalized()

	upper_node.transform.basis = upper_parent_basis_model.inverse() * upper_basis_model

	var y_l := -lower_dir
	var z_l := x_axis.cross(y_l).normalized()
	var lower_basis_model := Basis(x_axis, y_l, z_l).orthonormalized()
	lower_node.transform.basis = upper_basis_model.inverse() * lower_basis_model
	return float(ik["bend_angle_deg"])


# ---------------------------------------------------------------------------
# Humanoid Procedural + 2-Bone IK Update
# ---------------------------------------------------------------------------
func _update_humanoid(
	delta: float,
	active_state: int,
	world_origin: Vector3,
	disp: Vector3,
	ds: float,
	velocity: Vector3,
	is_grounded: bool
) -> void:
	var inv_model := model_root.global_transform.affine_inverse()
	var model_basis := model_root.global_transform.basis.orthonormalized()
	var fwd_w := Vector3(model_basis.z.x, 0.0, model_basis.z.z)
	fwd_w = fwd_w.normalized() if fwd_w.length_squared() > 1e-5 else Vector3.BACK
	var move_dir_w := fwd_w
	if ds > 0.0005:
		move_dir_w = Vector3(disp.x, 0.0, disp.z).normalized()
	elif Vector2(velocity.x, velocity.z).length() > 0.15:
		move_dir_w = Vector3(velocity.x, 0.0, velocity.z).normalized()
	var left_w := Vector3.UP.cross(fwd_w).normalized()

	var torso_rest_p: Vector3 = _rest_pos.get("Part_torso", Vector3(0.0, _rest_hip_y, 0.0)) as Vector3
	var torso_y_off := 0.0
	var torso_z_off := 0.0
	var torso_euler := Vector3.ZERO
	var head_euler := Vector3.ZERO

	# 1. Pose torso & head for current state
	match active_state:
		MotionState.WALK:
			var stride_wave := sin(_stride_phase * TAU)
			var bounce := -cos(_stride_phase * TAU * 2.0) * 0.016
			torso_y_off = -0.042 + bounce
			torso_euler = Vector3(6.0, -5.5 * stride_wave, 2.0 * stride_wave)
			head_euler = Vector3(-4.0, 4.0 * stride_wave, -1.5 * stride_wave)
		MotionState.RUN:
			var stride_wave := sin(_stride_phase * TAU)
			var bounce := -cos(_stride_phase * TAU * 2.0) * 0.026
			torso_y_off = -0.070 + bounce
			torso_euler = Vector3(14.0, -9.0 * stride_wave, 3.5 * stride_wave)
			head_euler = Vector3(-10.0, 7.0 * stride_wave, -2.5 * stride_wave)
		MotionState.JUMP:
			var vy_tilt := clampf(-velocity.y * 1.4, -8.0, 10.0)
			torso_y_off = -0.015
			torso_euler = Vector3(11.0 + vy_tilt, 0.0, -3.0)
			head_euler = Vector3(-8.0, 0.0, 2.0)
		MotionState.GLIDE:
			var breeze := sin(_idle_time * 3.8)
			torso_y_off = 0.00
			torso_euler = Vector3(20.0 + 1.2 * breeze, 0.0, 2.0 * sin(_idle_time * 2.4))
			head_euler = Vector3(-14.0, 0.0, 0.0)
		MotionState.ATTACK:
			var u := clampf(_oneshot_elapsed / maxf(0.05, _oneshot_duration), 0.0, 1.0)
			var lunge := sin(u * PI)
			var twist := -28.0 * sin(u * PI * 0.7) if u < 0.45 else 26.0 * sin((u - 0.45) / 0.55 * PI)
			torso_y_off = -0.05 * lunge
			torso_z_off = 0.09 * lunge
			torso_euler = Vector3(14.0 * lunge, twist, 0.0)
			head_euler = Vector3(-8.0 * lunge, -0.5 * twist, 0.0)
		MotionState.CAST:
			var u := clampf(_oneshot_elapsed / maxf(0.05, _oneshot_duration), 0.0, 1.0)
			var pulse := sin(u * PI)
			torso_y_off = 0.05 * pulse
			torso_euler = Vector3(-8.0 * pulse, 0.0, 0.0)
			head_euler = Vector3(-12.0 * pulse, 0.0, 0.0)
		MotionState.HIT:
			var u := clampf(_oneshot_elapsed / maxf(0.05, _oneshot_duration), 0.0, 1.0)
			var flinch := sin(u * PI)
			torso_y_off = -0.03 * flinch
			torso_z_off = -0.08 * flinch
			torso_euler = Vector3(-20.0 * flinch, 10.0 * flinch, -6.0 * flinch)
			head_euler = Vector3(-14.0 * flinch, -8.0 * flinch, 6.0 * flinch)
		MotionState.VICTORY:
			var u := clampf(_oneshot_elapsed / maxf(0.05, _oneshot_duration), 0.0, 1.0)
			var hop := absf(sin(u * PI * 2.0))
			torso_y_off = 0.12 * hop
			torso_euler = Vector3(-4.0 * hop, 0.0, 0.0)
		_:
			var breath := sin(_idle_time * 2.4)
			torso_y_off = -0.015 + breath * 0.010
			torso_euler = Vector3(1.5 + breath * 1.2, 0.0, 0.0)
			head_euler = Vector3(-1.0 - breath * 1.0, sin(_idle_time * 1.1) * 2.5, 0.0)

	_torso_offset_y = torso_y_off
	part_torso.position = torso_rest_p + Vector3(0.0, torso_y_off, torso_z_off)
	_set_part_euler(part_torso, torso_euler)
	if part_head != null:
		_set_part_euler(part_head, head_euler)

	var torso_xform_model := part_torso.transform

	# 2. Update leg foot targets (World-space PLANTED vs SWINGING for walk/run; procedural for jump/glide)
	if active_state in [MotionState.WALK, MotionState.RUN] and is_grounded:
		_idle_settle_timer = 0.0
		var cycle_len := _run_stride_len if active_state == MotionState.RUN else _walk_stride_len
		var step_h := _run_step_height if active_state == MotionState.RUN else _walk_step_height
		var lead_m := 0.25 * cycle_len
		var max_leash := 0.56 * cycle_len

		for i in range(leg_chains.size()):
			var chain := leg_chains[i]
			var sign_x := 1.0 if i == 0 else -1.0
			var is_swing := ((i == 0 and _stride_phase < 0.5) or (i == 1 and _stride_phase >= 0.5)) and ds > 0.00001
			if is_swing and not _foot_prev_swing[i]:
				_foot_swing_start[i] = _foot_world[i]
				_foot_state[i] = FootState.SWINGING
			elif not is_swing and _foot_prev_swing[i]:
				_foot_world[i].y = _sample_ground_y(_foot_world[i], world_origin.y)
				_foot_state[i] = FootState.PLANTED
			_foot_prev_swing[i] = is_swing

			if is_swing:
				var u := (_stride_phase * 2.0) if i == 0 else ((_stride_phase - 0.5) * 2.0)
				u = clampf(u, 0.0, 1.0)
				var ease_u := u * u * (3.0 - 2.0 * u)
				var target_w := world_origin + move_dir_w * lead_m + left_w * (sign_x * _stance_half_width)
				target_w.y = _sample_ground_y(target_w, world_origin.y)
				var next_w := _foot_swing_start[i].lerp(target_w, ease_u)
				next_w.y = lerpf(_foot_swing_start[i].y, target_w.y, ease_u) + sin(u * PI) * step_h
				_foot_world[i] = next_w
				_foot_state[i] = FootState.SWINGING
			else:
				# PLANTED: freeze XZ in world space! Only apply leash if character turned/drifted out of reach.
				_foot_state[i] = FootState.PLANTED
				var h_off := Vector2(_foot_world[i].x - world_origin.x, _foot_world[i].z - world_origin.z)
				if h_off.length() > max_leash:
					var clamped_xz := world_origin + left_w * (sign_x * _stance_half_width)
					clamped_xz.y = _sample_ground_y(clamped_xz, world_origin.y)
					_foot_world[i] = clamped_xz
	elif active_state == MotionState.JUMP:
		for i in range(leg_chains.size()):
			var sign_x := 1.0 if i == 0 else -1.0
			var tgt_local := Vector3(sign_x * _stance_half_width, 0.24, 0.16) if i == 0 else Vector3(sign_x * _stance_half_width, 0.06, -0.14)
			_foot_world[i] = model_root.global_transform * tgt_local
			_foot_state[i] = FootState.SWINGING
			_foot_prev_swing[i] = false
	elif active_state == MotionState.GLIDE:
		for i in range(leg_chains.size()):
			var sign_x := 1.0 if i == 0 else -1.0
			var flutter := sin(_idle_time * 4.5 + float(i) * PI * 0.85)
			var tgt_local := Vector3(sign_x * _stance_half_width, 0.10 + 0.04 * flutter, -0.24 - 0.05 * flutter)
			_foot_world[i] = model_root.global_transform * tgt_local
			_foot_state[i] = FootState.SWINGING
			_foot_prev_swing[i] = false
	else:
		# IDLE / Combat stance: settle any swinging or turned foot cleanly to rest stance & lock
		_idle_settle_timer += delta
		for i in range(leg_chains.size()):
			var chain := leg_chains[i]
			var roff: Vector3 = chain["rest_offset_local"] as Vector3
			var rest_w := world_origin + model_basis * roff
			rest_w.y = _sample_ground_y(rest_w, world_origin.y)
			if _foot_state[i] == FootState.SWINGING or _foot_world[i].distance_to(rest_w) > 0.025:
				_foot_world[i] = _foot_world[i].lerp(rest_w, clampf(delta * 16.0, 0.0, 1.0))
				if _foot_world[i].distance_to(rest_w) < 0.015:
					_foot_world[i] = rest_w
					_foot_state[i] = FootState.PLANTED
			else:
				_foot_world[i].y = _sample_ground_y(_foot_world[i], world_origin.y)
				_foot_state[i] = FootState.PLANTED
			_foot_prev_swing[i] = false

	# 3. Solve 2-Bone IK for both legs
	for i in range(leg_chains.size()):
		var chain := leg_chains[i]
		var up := chain["upper"] as Node3D
		var lo := chain["lower"] as Node3D
		var hip_pos_model := torso_xform_model * up.position
		var foot_target_model := inv_model * _foot_world[i]
		var pole_dir := (torso_xform_model.basis * (chain["pole_local"] as Vector3)).normalized()
		_foot_knee_deg[i] = _apply_two_bone_chain_in_model_space(
			up,
			lo,
			torso_xform_model.basis,
			hip_pos_model,
			foot_target_model,
			float(chain["len_upper"]),
			float(chain["len_lower"]),
			pole_dir,
			true
		)

	# 4. Solve 2-Bone IK for both arms
	_update_humanoid_arms(active_state, torso_xform_model)


func _update_humanoid_arms(active_state: int, torso_xform_model: Transform3D) -> void:
	if arm_chains.is_empty():
		return

	var breath := sin(_idle_time * 2.4)
	var stride_sway := sin(_stride_phase * TAU)

	for side_key in ["arm_l", "arm_r"]:
		if not arm_chains.has(side_key):
			continue
		var arm := arm_chains[side_key] as Dictionary
		var up := arm["upper"] as Node3D
		var lo := arm["lower"] as Node3D
		var lu := float(arm["len_upper"])
		var ll := float(arm["len_lower"])
		var sgn := float(arm["side_sign"])
		var shoulder_model := torso_xform_model * up.position

		var target_model := shoulder_model + Vector3(sgn * 0.03, -(lu + ll) * 0.94, 0.05)
		var pole_dir := Vector3(sgn * 0.25, 0.0, -1.0).normalized()

		match active_state:
			MotionState.WALK:
				# Counter-phase arm swing (+Z forward when opposite leg swings forward!)
				var phase_s := -stride_sway if sgn > 0.0 else stride_sway
				var z_sw := phase_s * 0.22
				var y_lift := 0.06 + maxf(0.0, phase_s) * 0.07
				target_model = shoulder_model + Vector3(sgn * 0.04, -(lu + ll) + y_lift, z_sw + 0.04)
				pole_dir = Vector3(sgn * 0.30, 0.0, -1.0).normalized()
			MotionState.RUN:
				var phase_s := -stride_sway if sgn > 0.0 else stride_sway
				var z_sw := phase_s * 0.28 + 0.08
				var y_lift := 0.14 + maxf(0.0, phase_s) * 0.08
				target_model = shoulder_model + Vector3(sgn * 0.05, -(lu + ll) + y_lift, z_sw)
				pole_dir = Vector3(sgn * 0.35, -0.1, -1.0).normalized()
			MotionState.JUMP:
				if sgn > 0.0:
					target_model = shoulder_model + Vector3(0.14, 0.20, 0.22)
				else:
					target_model = shoulder_model + Vector3(-0.16, -0.18, -0.14)
				pole_dir = Vector3(sgn * 0.45, -0.2, -1.0).normalized()
			MotionState.GLIDE:
				target_model = _glider_left_local if sgn > 0.0 else _glider_right_local
				pole_dir = Vector3(sgn * 0.40, -0.55, -0.75).normalized()
			MotionState.ATTACK:
				var u := clampf(_oneshot_elapsed / maxf(0.05, _oneshot_duration), 0.0, 1.0)
				if sgn < 0.0:
					if u < 0.42:
						target_model = shoulder_model + Vector3(-0.14, 0.28, -0.12)
					else:
						var f := (u - 0.42) / 0.58
						target_model = shoulder_model + Vector3(-0.04 + 0.14 * f, -0.04 - 0.10 * f, 0.36)
				else:
					target_model = shoulder_model + Vector3(0.12, -0.18, -0.12)
			MotionState.CAST:
				var u := clampf(_oneshot_elapsed / maxf(0.05, _oneshot_duration), 0.0, 1.0)
				var lift := sin(u * PI)
				target_model = shoulder_model + Vector3(sgn * 0.08, 0.26 * lift - 0.12 * (1.0 - lift), 0.24)
			MotionState.HIT:
				var u := clampf(_oneshot_elapsed / maxf(0.05, _oneshot_duration), 0.0, 1.0)
				var fl := sin(u * PI)
				target_model = shoulder_model + Vector3(sgn * 0.16 * fl, -0.22, -0.12 * fl)
			MotionState.VICTORY:
				var u := clampf(_oneshot_elapsed / maxf(0.05, _oneshot_duration), 0.0, 1.0)
				var raise := sin(u * PI)
				target_model = shoulder_model + Vector3(sgn * 0.10, 0.30 * raise - 0.16 * (1.0 - raise), 0.14)
			_:
				target_model = shoulder_model + Vector3(sgn * 0.03, -(lu + ll) + 0.04 + 0.01 * breath, 0.05)

		var bend := _apply_two_bone_chain_in_model_space(
			up,
			lo,
			torso_xform_model.basis,
			shoulder_model,
			target_model,
			lu,
			ll,
			pole_dir,
			false
		)
		if sgn > 0.0:
			_elbow_l_deg = bend
		else:
			_elbow_r_deg = bend


# ---------------------------------------------------------------------------
# Wolf Quadruped Procedural + 4x 2-Bone IK Update
# ---------------------------------------------------------------------------
func _update_quadruped(
	delta: float,
	active_state: int,
	world_origin: Vector3,
	disp: Vector3,
	ds: float,
	is_grounded: bool
) -> void:
	var inv_model := model_root.global_transform.affine_inverse()
	var model_basis := model_root.global_transform.basis.orthonormalized()
	var fwd_w := Vector3(model_basis.z.x, 0.0, model_basis.z.z).normalized()
	var move_dir_w := Vector3(disp.x, 0.0, disp.z).normalized() if ds > 0.0005 else fwd_w
	var left_w := Vector3.UP.cross(fwd_w).normalized()

	var torso_rest_p: Vector3 = _rest_pos.get("Part_torso", Vector3(0.0, _rest_hip_y, 0.0)) as Vector3
	var breath := sin(_idle_time * 2.6)
	var stride_w := sin(_stride_phase * TAU)

	var y_off := breath * 0.012
	var t_euler := Vector3(breath * 1.2, 0.0, 0.0)
	if active_state in [MotionState.WALK, MotionState.RUN]:
		y_off = -0.025 + absf(stride_w) * 0.022
		t_euler = Vector3(5.0 * cos(_stride_phase * TAU), 3.0 * stride_w, 0.0)
	elif active_state == MotionState.ATTACK:
		var l := sin(clampf(_oneshot_elapsed / maxf(0.05, _oneshot_duration), 0.0, 1.0) * PI)
		y_off = 0.06 * l
		t_euler = Vector3(-14.0 * l, 0.0, 0.0)
	elif active_state == MotionState.HIT:
		var f := sin(clampf(_oneshot_elapsed / maxf(0.05, _oneshot_duration), 0.0, 1.0) * PI)
		t_euler = Vector3(-16.0 * f, 8.0 * f, 0.0)

	_torso_offset_y = y_off
	part_torso.position = torso_rest_p + Vector3(0.0, y_off, 0.0)
	_set_part_euler(part_torso, t_euler)
	if part_head != null:
		_set_part_euler(part_head, Vector3(-t_euler.x * 0.5, sin(_idle_time * 1.4) * 4.0, 0.0))
	if part_tail != null:
		var wag_spd := 7.0 if active_state in [MotionState.WALK, MotionState.RUN] else 3.5
		_set_part_euler(part_tail, Vector3(8.0 * sin(_idle_time * wag_spd), 16.0 * sin(_idle_time * wag_spd * 0.8), 0.0))

	var torso_xform_model := part_torso.transform
	var cycle_len := _run_stride_len if active_state == MotionState.RUN else _walk_stride_len
	var step_h := _run_step_height if active_state == MotionState.RUN else _walk_step_height
	var lead_m := 0.24 * cycle_len
	var max_leash := 0.58 * cycle_len

	for i in range(leg_chains.size()):
		var chain := leg_chains[i]
		var roff: Vector3 = chain["rest_offset_local"] as Vector3
		var duty := float(chain.get("duty", 0.54))
		var ph := fposmod(_stride_phase + float(chain.get("phase_offset", 0.0)), 1.0)
		var is_swing := (active_state in [MotionState.WALK, MotionState.RUN]) and is_grounded and ds > 0.00001 and (ph >= duty)

		if is_swing and not _foot_prev_swing[i]:
			_foot_swing_start[i] = _foot_world[i]
		elif not is_swing and _foot_prev_swing[i]:
			_foot_world[i].y = _sample_ground_y(_foot_world[i], world_origin.y)
		_foot_prev_swing[i] = is_swing

		if is_swing:
			var u := clampf((ph - duty) / maxf(0.05, 1.0 - duty), 0.0, 1.0)
			var ease_u := u * u * (3.0 - 2.0 * u)
			var rest_w := world_origin + model_basis * roff
			var target_w := rest_w + move_dir_w * lead_m
			target_w.y = _sample_ground_y(target_w, world_origin.y)
			var next_w := _foot_swing_start[i].lerp(target_w, ease_u)
			next_w.y = lerpf(_foot_swing_start[i].y, target_w.y, ease_u) + sin(u * PI) * step_h
			_foot_world[i] = next_w
			_foot_state[i] = FootState.SWINGING
		elif active_state in [MotionState.WALK, MotionState.RUN] and is_grounded:
			_foot_state[i] = FootState.PLANTED
			var rest_w := world_origin + model_basis * roff
			if _foot_world[i].distance_to(rest_w) > max_leash:
				rest_w.y = _sample_ground_y(rest_w, world_origin.y)
				_foot_world[i] = rest_w
		else:
			var rest_w := world_origin + model_basis * roff
			rest_w.y = _sample_ground_y(rest_w, world_origin.y)
			_foot_world[i] = _foot_world[i].lerp(rest_w, clampf(delta * 14.0, 0.0, 1.0))
			_foot_state[i] = FootState.PLANTED

		var up := chain["upper"] as Node3D
		var lo := chain["lower"] as Node3D
		var hip_pos_model := torso_xform_model * up.position
		var foot_target_model := inv_model * _foot_world[i]
		var pole_dir := (torso_xform_model.basis * (chain["pole_local"] as Vector3)).normalized()
		_foot_knee_deg[i] = _apply_two_bone_chain_in_model_space(
			up,
			lo,
			torso_xform_model.basis,
			hip_pos_model,
			foot_target_model,
			float(chain["len_upper"]),
			float(chain["len_lower"]),
			pole_dir,
			true
		)
	var _unused_lw := left_w


# ---------------------------------------------------------------------------
# Slime Elastic Bounce + Sprout Sway
# ---------------------------------------------------------------------------
func _update_slime(active_state: int, ds: float, _velocity: Vector3) -> void:
	var torso_rest_p: Vector3 = _rest_pos.get("Part_torso", Vector3.ZERO) as Vector3
	var bob := sin(_idle_time * 3.0)
	var hop := absf(sin(_stride_phase * PI)) if (active_state in [MotionState.WALK, MotionState.RUN] and ds > 0.0001) else 0.0

	var sy := 1.0 + 0.055 * bob
	var sxz := 1.0 - 0.03 * bob
	var y_off := 0.0

	if active_state in [MotionState.WALK, MotionState.RUN]:
		y_off = 0.16 * hop
		var squash := 1.0 - 0.16 * (1.0 - hop) + 0.14 * hop
		sy = squash
		sxz = 1.0 / sqrt(maxf(0.65, squash))
	elif active_state == MotionState.ATTACK:
		var u := sin(clampf(_oneshot_elapsed / maxf(0.05, _oneshot_duration), 0.0, 1.0) * PI)
		y_off = 0.18 * u
		sy = 1.0 + 0.18 * u
		sxz = 1.0 - 0.09 * u
	elif active_state == MotionState.HIT:
		var u := sin(clampf(_oneshot_elapsed / maxf(0.05, _oneshot_duration), 0.0, 1.0) * PI)
		sy = 1.0 - 0.24 * u
		sxz = 1.0 + 0.14 * u

	_torso_offset_y = y_off
	part_torso.position = torso_rest_p + Vector3(0.0, y_off, 0.0)
	part_torso.scale = Vector3(sxz, sy, sxz)
	if part_head != null:
		_set_part_euler(part_head, Vector3(-12.0 * hop + 4.0 * bob, 0.0, 6.0 * sin(_idle_time * 2.2)))


func get_foot_debug_state() -> Dictionary:
	var feet: Array[Dictionary] = []
	for i in range(leg_chains.size()):
		feet.append({
			"key": str(leg_chains[i]["key"]),
			"state": "PLANTED" if _foot_state[i] == FootState.PLANTED else "SWINGING",
			"world_pos": _foot_world[i],
			"knee_angle_deg": snappedf(_foot_knee_deg[i], 0.01),
		})
	return {
		"rig_type": rig_type,
		"archetype": archetype,
		"stride_phase": snappedf(_stride_phase, 0.0001),
		"total_distance_m": snappedf(_total_distance_m, 0.0001),
		"elbow_l_deg": snappedf(_elbow_l_deg, 0.01),
		"elbow_r_deg": snappedf(_elbow_r_deg, 0.01),
		"torso_offset_y": snappedf(_torso_offset_y, 0.0001),
		"feet": feet,
	}
