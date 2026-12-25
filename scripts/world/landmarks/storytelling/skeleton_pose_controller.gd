class_name SkeletonPoseController
extends RefCounted

# Applies static bone-pose rotations for environmental corpse vignettes.


static func pose_corpse_skeleton(inst: Node3D, skel: Skeleton3D, pose_kind: String) -> void:
	var add_delta := func(bname: String, axis: Vector3, deg: float) -> void:
		var bi := skel.find_bone(bname)
		if bi >= 0:
			var cur := skel.get_bone_pose_rotation(bi)
			skel.set_bone_pose_rotation(bi, cur * Quaternion(axis.normalized(), deg_to_rad(deg)))

	match pose_kind:
		"seated_drive":
			inst.position.y = -0.36
			add_delta.call("thigh_l", Vector3.LEFT, 82.0)
			add_delta.call("thigh_r", Vector3.LEFT, 82.0)
			add_delta.call("calf_l", Vector3.RIGHT, 78.0)
			add_delta.call("calf_r", Vector3.RIGHT, 78.0)
			add_delta.call("spine_01", Vector3.RIGHT, 6.0)
			add_delta.call("head", Vector3.RIGHT, 4.0)
			add_delta.call("upperarm_l", Vector3.LEFT, 58.0)
			add_delta.call("upperarm_r", Vector3.LEFT, 58.0)
			add_delta.call("lowerarm_l", Vector3.LEFT, 26.0)
			add_delta.call("lowerarm_r", Vector3.LEFT, 26.0)
		"seated_slump":
			inst.position.y = -0.36
			add_delta.call("thigh_l", Vector3.LEFT, 82.0)
			add_delta.call("thigh_r", Vector3.LEFT, 82.0)
			add_delta.call("calf_l", Vector3.RIGHT, 78.0)
			add_delta.call("calf_r", Vector3.RIGHT, 78.0)
			add_delta.call("spine_01", Vector3.LEFT, 22.0)
			add_delta.call("spine_02", Vector3.LEFT, 16.0)
			add_delta.call("head", Vector3.LEFT, 26.0)
			add_delta.call("upperarm_l", Vector3.LEFT, 24.0)
			add_delta.call("upperarm_r", Vector3.LEFT, 28.0)
			add_delta.call("lowerarm_l", Vector3.LEFT, 32.0)
			add_delta.call("lowerarm_r", Vector3.LEFT, 36.0)
		"lying_flat":
			inst.position.y = 0.14
			inst.rotation.x = deg_to_rad(90.0)
			add_delta.call("head", Vector3.FORWARD, 18.0)
			add_delta.call("upperarm_l", Vector3.FORWARD, 22.0)
			add_delta.call("upperarm_r", Vector3.BACK, 18.0)
			add_delta.call("lowerarm_l", Vector3.LEFT, 34.0)
			add_delta.call("lowerarm_r", Vector3.LEFT, 24.0)
			add_delta.call("thigh_l", Vector3.FORWARD, 6.0)
			add_delta.call("thigh_r", Vector3.BACK, 8.0)
			add_delta.call("calf_l", Vector3.RIGHT, 14.0)
			add_delta.call("calf_r", Vector3.RIGHT, 22.0)
		"curled_ground":
			inst.position.y = 0.16
			inst.rotation.z = deg_to_rad(86.0)
			add_delta.call("thigh_l", Vector3.LEFT, 70.0)
			add_delta.call("thigh_r", Vector3.LEFT, 62.0)
			add_delta.call("calf_l", Vector3.RIGHT, 88.0)
			add_delta.call("calf_r", Vector3.RIGHT, 82.0)
			add_delta.call("spine_01", Vector3.LEFT, 22.0)
			add_delta.call("head", Vector3.LEFT, 24.0)
			add_delta.call("upperarm_l", Vector3.LEFT, 38.0)
			add_delta.call("upperarm_r", Vector3.LEFT, 30.0)
			add_delta.call("lowerarm_l", Vector3.LEFT, 58.0)
			add_delta.call("lowerarm_r", Vector3.LEFT, 48.0)
		_:
			inst.position.y = -0.72
			add_delta.call("thigh_l", Vector3.LEFT, 82.0)
			add_delta.call("thigh_r", Vector3.LEFT, 78.0)
			add_delta.call("calf_l", Vector3.RIGHT, 14.0)
			add_delta.call("calf_r", Vector3.RIGHT, 22.0)
			add_delta.call("spine_01", Vector3.RIGHT, 14.0)
			add_delta.call("spine_03", Vector3.LEFT, 16.0)
			add_delta.call("head", Vector3.LEFT, 28.0)
			add_delta.call("head", Vector3.FORWARD, 18.0)
			add_delta.call("upperarm_l", Vector3.LEFT, 16.0)
			add_delta.call("upperarm_r", Vector3.LEFT, 18.0)
			add_delta.call("lowerarm_l", Vector3.LEFT, 22.0)
			add_delta.call("lowerarm_r", Vector3.LEFT, 18.0)
	skel.force_update_all_bone_transforms()
