class_name SkeletonPoseController
extends RefCounted

## Anatomically accurate character-space skeleton poser for MakeHuman `base_body_anim.glb`.
## Converts character-space rotations (+X = character LEFT, +Y = UP, +Z = FORWARD) into each
## bone's actual local pose frame using its current global rest/pose basis, eliminating twisted
## elbows, backward-tilted heads, and rigid mannequin arms.


static func pose_corpse_skeleton(inst: Node3D, skel: Skeleton3D, pose_kind: String) -> void:
	skel.reset_bone_poses()
	skel.force_update_all_bone_transforms()

	match pose_kind:
		"seated_drive":
			# Seated upright against the driver seatback, hands gripping exact 10-and-2 wheel rim
			inst.position.y = -0.34
			_rot_chain_seated(skel, true)
			_rot_char(skel, "spine_01", Vector3.RIGHT, -4.0)
			_rot_char(skel, "spine_02", Vector3.RIGHT, -3.0)
			_rot_char(skel, "spine_03", Vector3.RIGHT, 4.0)
			_rot_char(skel, "neck_01", Vector3.RIGHT, 4.0)
			_rot_char(skel, "head", Vector3.RIGHT, 2.0)
			_apply_wheel_arms(skel, 0.0, 0.0)
		"seated_passenger":
			# Seated upright in passenger seat with relaxed arms resting on thighs/lap
			inst.position.y = -0.34
			_rot_chain_seated(skel, true)
			_rot_char(skel, "spine_01", Vector3.RIGHT, -5.0)
			_rot_char(skel, "spine_02", Vector3.RIGHT, -2.0)
			_rot_char(skel, "neck_01", Vector3.RIGHT, 4.0)
			_rot_char(skel, "head", Vector3.RIGHT, 2.0)
			_solve_two_bone_arm(skel, "l", Vector3(0.24, 1.06, 0.14), Vector3(0.14, 0.90, 0.36))
			_solve_two_bone_arm(skel, "r", Vector3(-0.24, 1.06, 0.14), Vector3(-0.14, 0.90, 0.36))
			_curl_fingers(skel, "l", 0.35)
			_curl_fingers(skel, "r", 0.35)
		"seated_slump":
			# Fatal crash slump: torso pitched forward onto seatbelt, chin dropped heavy onto chest, limp arms
			inst.position.y = -0.34
			_rot_chain_seated(skel, false)
			_rot_char(skel, "spine_01", Vector3.RIGHT, 14.0)
			_rot_char(skel, "spine_02", Vector3.RIGHT, 16.0)
			_rot_char(skel, "spine_03", Vector3.FORWARD, -8.0)
			_rot_char(skel, "neck_01", Vector3.RIGHT, 24.0)
			_rot_char(skel, "head", Vector3.RIGHT, 22.0)
			_rot_char(skel, "head", Vector3.FORWARD, -16.0)
			_rot_char(skel, "head", Vector3.UP, 14.0)
			# Limp arms resting naturally down onto thighs/lap (zero clipping out the door!)
			_rot_char(skel, "clavicle_l", Vector3.FORWARD, -6.0)
			_rot_char(skel, "clavicle_r", Vector3.FORWARD, 6.0)
			_solve_two_bone_arm(skel, "l", Vector3(0.24, 1.00, 0.14), Vector3(0.11, 0.90, 0.34))
			_solve_two_bone_arm(skel, "r", Vector3(-0.24, 0.98, 0.16), Vector3(-0.10, 0.89, 0.36))
			_curl_fingers(skel, "l", 0.35)
			_curl_fingers(skel, "r", 0.35)
		"lying_flat":
			# Natural limp fallen pose flat along the cargo load floor
			inst.position.y = 0.14
			inst.rotation.x = deg_to_rad(90.0)
			_rot_char(skel, "spine_01", Vector3.FORWARD, 4.0)
			_rot_char(skel, "neck_01", Vector3.UP, 16.0)
			_rot_char(skel, "head", Vector3.UP, 22.0)
			_rot_char(skel, "head", Vector3.FORWARD, 12.0)
			_rot_char(skel, "upperarm_l", Vector3.FORWARD, -18.0)
			_rot_char(skel, "lowerarm_l", Vector3.RIGHT, -28.0)
			_rot_char(skel, "lowerarm_l", Vector3.UP, -18.0)
			_rot_char(skel, "upperarm_r", Vector3.FORWARD, 24.0)
			_rot_char(skel, "lowerarm_r", Vector3.RIGHT, -22.0)
			_rot_char(skel, "thigh_l", Vector3.FORWARD, -8.0)
			_rot_char(skel, "thigh_r", Vector3.FORWARD, 10.0)
			_rot_char(skel, "calf_l", Vector3.RIGHT, 14.0)
			_rot_char(skel, "calf_r", Vector3.RIGHT, 22.0)
			_curl_fingers(skel, "l", 0.30)
			_curl_fingers(skel, "r", 0.30)
		"curled_ground":
			inst.position.y = 0.16
			inst.rotation.z = deg_to_rad(86.0)
			_rot_char(skel, "thigh_l", Vector3.RIGHT, -68.0)
			_rot_char(skel, "thigh_r", Vector3.RIGHT, -58.0)
			_rot_char(skel, "calf_l", Vector3.RIGHT, 86.0)
			_rot_char(skel, "calf_r", Vector3.RIGHT, 78.0)
			_rot_char(skel, "spine_01", Vector3.RIGHT, 20.0)
			_rot_char(skel, "neck_01", Vector3.RIGHT, 18.0)
			_rot_char(skel, "head", Vector3.RIGHT, 20.0)
			_rot_char(skel, "upperarm_l", Vector3.RIGHT, -36.0)
			_rot_char(skel, "upperarm_l", Vector3.FORWARD, -18.0)
			_rot_char(skel, "lowerarm_l", Vector3.RIGHT, -56.0)
			_rot_char(skel, "upperarm_r", Vector3.RIGHT, -28.0)
			_rot_char(skel, "upperarm_r", Vector3.FORWARD, 18.0)
			_rot_char(skel, "lowerarm_r", Vector3.RIGHT, -46.0)
		_:
			# Seated slumped against a wall/tree
			inst.position.y = -0.72
			_rot_char(skel, "thigh_l", Vector3.RIGHT, -84.0)
			_rot_char(skel, "thigh_r", Vector3.RIGHT, -78.0)
			_rot_char(skel, "calf_l", Vector3.RIGHT, 18.0)
			_rot_char(skel, "calf_r", Vector3.RIGHT, 24.0)
			_rot_char(skel, "spine_01", Vector3.RIGHT, -10.0)
			_rot_char(skel, "spine_02", Vector3.RIGHT, 14.0)
			_rot_char(skel, "neck_01", Vector3.RIGHT, 22.0)
			_rot_char(skel, "head", Vector3.RIGHT, 20.0)
			_rot_char(skel, "head", Vector3.FORWARD, -18.0)
			_rot_char(skel, "upperarm_l", Vector3.FORWARD, -22.0)
			_rot_char(skel, "upperarm_r", Vector3.FORWARD, 22.0)
			_rot_char(skel, "lowerarm_l", Vector3.RIGHT, -28.0)
			_rot_char(skel, "lowerarm_r", Vector3.RIGHT, -22.0)
	skel.force_update_all_bone_transforms()


## Live procedural driving animation for Shots 0-2: breathing chest, steering yank, glances & crash recoil!
static func update_driving_rig(skel: Skeleton3D, t: float, steer_norm: float, look_yaw_deg: float, panic_norm: float) -> void:
	if skel == null:
		return
	skel.reset_bone_poses()
	skel.force_update_all_bone_transforms()

	var breathe: float = sin(t * (2.4 + panic_norm * 5.0)) * (1.2 + panic_norm * 2.0)
	var bump: float = sin(t * 9.5) * 0.9 + cos(t * 15.0) * 0.5
	_rot_chain_seated(skel, true)
	# Lean forward gripping wheel when panicking, natural gentle road vibration otherwise
	_rot_char(skel, "spine_01", Vector3.RIGHT, -4.0 + panic_norm * 10.0 + breathe * 0.6)
	_rot_char(skel, "spine_02", Vector3.RIGHT, -2.0 + panic_norm * 8.0 + bump * 0.5)
	_rot_char(skel, "spine_03", Vector3.RIGHT, 4.0 + panic_norm * 4.0)
	_rot_char(skel, "spine_03", Vector3.UP, steer_norm * -5.0)
	_rot_char(skel, "neck_01", Vector3.RIGHT, 4.0 - panic_norm * 8.0)
	_rot_char(skel, "head", Vector3.RIGHT, 2.0 - panic_norm * 6.0 + bump * 0.7)
	_rot_char(skel, "head", Vector3.UP, look_yaw_deg)
	_rot_char(skel, "head", Vector3.FORWARD, steer_norm * -5.0)
	_apply_wheel_arms(skel, steer_norm, panic_norm)
	skel.force_update_all_bone_transforms()


static func _rot_chain_seated(skel: Skeleton3D, brace_feet: bool) -> void:
	# Character +X is LEFT: -deg swings hanging limbs FORWARD (+Z); +deg bends knees BACK (-Z)
	_rot_char(skel, "thigh_l", Vector3.RIGHT, -84.0)
	_rot_char(skel, "thigh_l", Vector3.UP, 6.0)
	_rot_char(skel, "thigh_r", Vector3.RIGHT, -84.0)
	_rot_char(skel, "thigh_r", Vector3.UP, -6.0)
	_rot_char(skel, "calf_l", Vector3.RIGHT, 78.0 if brace_feet else 84.0)
	_rot_char(skel, "calf_r", Vector3.RIGHT, 74.0 if brace_feet else 84.0)
	_rot_char(skel, "foot_l", Vector3.RIGHT, -10.0)
	_rot_char(skel, "foot_r", Vector3.RIGHT, -14.0)


static func _apply_wheel_arms(skel: Skeleton3D, steer_norm: float, panic_norm: float) -> void:
	# Aim upperarm & lowerarm directly in skeleton space onto realistic 10-and-2 steering wheel grip!
	# Steering wheel rim center in driver van-space: (-1.645, 1.21, 0.46), r ~ 0.195 ->
	# relative to inst.origin (hip at (-1.26, 0.34, 0.47)): fwd z ~ +0.39, height y ~ +0.87..+1.06 ->
	# WAIT: inst sits at y = -0.34 inside holder at y = +0.34, so inst.origin.y == 0.0 (van floor)!
	# Therefore wheel center height in skeleton space == 1.21m (10/2 rim ~ y=1.30, x=+/-0.18, z=0.39)!
	var yank_y: float = steer_norm * 0.08
	var pull_z: float = panic_norm * 0.02
	_solve_two_bone_arm(skel, "l", Vector3(0.24, 1.12, 0.22), Vector3(0.18, 1.30 + yank_y, 0.39 + pull_z))
	_solve_two_bone_arm(skel, "r", Vector3(-0.24, 1.12, 0.22), Vector3(-0.18, 1.30 - yank_y, 0.39 + pull_z))
	_curl_fingers(skel, "l", 0.92 + panic_norm * 0.25)
	_curl_fingers(skel, "r", 0.92 + panic_norm * 0.25)


static func _solve_two_bone_arm(skel: Skeleton3D, side: String, elbow_hint: Vector3, hand_tgt: Vector3) -> void:
	var u_name := "upperarm_" + side
	var l_name := "lowerarm_" + side
	var h_name := "hand_" + side
	var iu := skel.find_bone(u_name)
	var il := skel.find_bone(l_name)
	var ih := skel.find_bone(h_name)
	if iu < 0 or il < 0 or ih < 0:
		return
	# 1) Aim upperarm -> lowerarm toward elbow_hint in skeleton space
	var pu := skel.get_bone_global_pose(iu).origin
	var pl := skel.get_bone_global_pose(il).origin
	var cur_u_dir := (pl - pu).normalized()
	var tgt_u_dir := (elbow_hint - pu).normalized()
	_rotate_bone_global_delta(skel, iu, Quaternion(cur_u_dir, tgt_u_dir))
	# 2) Aim lowerarm -> hand toward hand_tgt in skeleton space (exact 10-and-2 rim contact!)
	pl = skel.get_bone_global_pose(il).origin
	var ph := skel.get_bone_global_pose(ih).origin
	var cur_l_dir := (ph - pl).normalized()
	var tgt_l_dir := (hand_tgt - pl).normalized()
	_rotate_bone_global_delta(skel, il, Quaternion(cur_l_dir, tgt_l_dir))


static func _rotate_bone_global_delta(skel: Skeleton3D, bi: int, skel_q: Quaternion) -> void:
	var g_rot := skel.get_bone_global_pose(bi).basis.orthonormalized()
	var local_q := (g_rot.inverse() * Basis(skel_q) * g_rot).get_rotation_quaternion()
	var cur := skel.get_bone_pose_rotation(bi)
	skel.set_bone_pose_rotation(bi, (cur * local_q).normalized())
	skel.force_update_all_bone_transforms()


static func _curl_fingers(skel: Skeleton3D, side: String, amount: float) -> void:
	for finger in ["index", "middle", "ring", "pinky"]:
		for seg_info in [["01", 0.92], ["02", 1.05], ["03", 0.72]]:
			var bname := "%s_%s_%s" % [finger, seg_info[0], side]
			var bi := skel.find_bone(bname)
			if bi >= 0:
				var rq := skel.get_bone_rest(bi).basis.get_rotation_quaternion()
				skel.set_bone_pose_rotation(bi, rq * Quaternion.from_euler(Vector3(amount * float(seg_info[1]), 0.0, 0.0)))
	var tb := skel.find_bone("thumb_01_" + side)
	if tb >= 0:
		var sign_z: float = 1.0 if side == "l" else -1.0
		var rq := skel.get_bone_rest(tb).basis.get_rotation_quaternion()
		skel.set_bone_pose_rotation(tb, rq * Quaternion.from_euler(Vector3(amount * 0.45, 0.0, sign_z * amount * 0.30)))


## Rotates bone `bname` around an axis in Skeleton/Character space (+X LEFT, +Y UP, +Z FORWARD).
static func _rot_char(skel: Skeleton3D, bname: String, char_axis: Vector3, deg: float) -> void:
	var bi := skel.find_bone(bname)
	if bi < 0:
		return
	var g_rot := skel.get_bone_global_pose(bi).basis.orthonormalized()
	var char_q := Basis(char_axis.normalized(), deg_to_rad(deg))
	var local_q := (g_rot.inverse() * char_q * g_rot).get_rotation_quaternion()
	var cur := skel.get_bone_pose_rotation(bi)
	skel.set_bone_pose_rotation(bi, (cur * local_q).normalized())
	skel.force_update_all_bone_transforms()
