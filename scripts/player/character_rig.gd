class_name CharacterRig
extends Node3D

const CHAR_BASE: String = "res://assets/characters/"
const LOOPING_CLIPS: Array[String] = [
	"idle", "idle_breathe", "idle_fidget", "idle_look",
	"walk", "walk_back", "run", "strafe_left", "strafe_right", "fall",
	"crouch_idle", "crouch_walk"
]

const PALM_MOUNT_LOCAL: Vector3 = Vector3(0.031, 0.096, 0.009)

# Real sourced CC0 3D models already in assets/models/props_hd & props
# rot_3p / rot_fp orient each prop naturally in the palm (3P) and viewmodel (FP)
const HELD_MODEL_SPECS: Dictionary = {
	"flashlight": {"path": "res://assets/models/props_hd/vintage_flashlight/vintage_flashlight.gltf", "size": 0.24, "rot_3p": Vector3(-0.469, -0.854, 3.139), "rot_fp": Vector3(-0.04, PI + 0.04, 0.0), "off_3p": Vector3(0.014, 0.036, -0.012)},
	"ration": {"path": "res://assets/models/props_hd/russian_food_cans_01/russian_food_cans_01.gltf", "size": 0.14, "rot_3p": Vector3(-0.469, -0.854, 3.139), "rot_fp": Vector3(0.15, 0.5, 0.0), "off_3p": Vector3(0.022, 0.024, 0.006)},
	"water": {"path": "res://assets/models/props_hd/plastic_bottle_gallon/plastic_bottle_gallon.gltf", "size": 0.22, "rot_3p": Vector3(-0.469, -0.854, 3.139), "rot_fp": Vector3(0.0, PI, 0.0), "off_3p": Vector3(0.020, 0.032, -0.017)},
	"canteen": {"path": "res://assets/models/props_hd/plastic_bottle_gallon/plastic_bottle_gallon.gltf", "size": 0.22, "rot_3p": Vector3(-0.469, -0.854, 3.139), "rot_fp": Vector3(0.0, PI, 0.0), "off_3p": Vector3(0.020, 0.032, -0.017)},
	"medkit": {"path": "res://assets/models/props_hd/medical_box/medical_box.gltf", "size": 0.22, "rot_3p": Vector3(1.102, -0.849, 1.575), "rot_fp": Vector3(0.15, 0.35, 0.0), "off_3p": Vector3(0.020, 0.053, -0.018)},
	"compass": {"path": "res://assets/models/props_hd/seadogs_compass/seadogs_compass.gltf", "size": 0.11, "rot_3p": Vector3(-0.469, -0.854, 3.139), "rot_fp": Vector3(0.55, 0.0, 0.0), "off_3p": Vector3(0.016, 0.027, 0.032)},
	"radio": {"path": "res://assets/models/props_hd/vintage_radio_transceiver/vintage_radio_transceiver.gltf", "size": 0.18, "rot_3p": Vector3(0.002, -2.423, -2.673), "rot_fp": Vector3(0.12, -0.25, 0.0), "off_3p": Vector3(0.005, 0.049, -0.006)},
	"knife": {"path": "res://assets/models/props_hd/fish_knife/fish_knife.gltf", "size": 0.24, "rot_3p": Vector3(0.002, -2.423, -1.102), "rot_fp": Vector3(0.25, -1.35, 0.15), "off_3p": Vector3(-0.046, 0.042, 0.040)},
	"tools": {"path": "res://assets/models/props_hd/adjustable_wrench/adjustable_wrench.gltf", "size": 0.25, "rot_3p": Vector3(0.002, -2.423, -1.102), "rot_fp": Vector3(0.35, 0.2, 0.1), "off_3p": Vector3(-0.042, 0.038, 0.036)},
	"mechanic_tools": {"path": "res://assets/models/props_hd/adjustable_wrench/adjustable_wrench.gltf", "size": 0.25, "rot_3p": Vector3(0.002, -2.423, -1.102), "rot_fp": Vector3(0.35, 0.2, 0.1), "off_3p": Vector3(-0.042, 0.038, 0.036)},
	"diesel": {"path": "res://assets/models/props_hd/metal_jerrycan_green/metal_jerrycan_green.gltf", "size": 0.30, "rot_3p": Vector3(-0.469, -0.854, 3.139), "rot_fp": Vector3(0.05, 0.4, 0.0), "off_3p": Vector3(0.037, 0.098, -0.033)},
	"battery": {"path": "res://assets/models/props/ammo_box/ammo_box.gltf", "size": 0.14, "rot_3p": Vector3(-0.469, -0.854, 3.139), "rot_fp": Vector3(0.15, 0.3, 0.0), "off_3p": Vector3(0.015, 0.040, -0.013)},
	"usgs_map": {"path": "res://assets/models/props_hd/clipboard/clipboard.gltf", "size": 0.24, "rot_3p": Vector3(-0.469, -0.854, 3.139), "rot_fp": Vector3(0.50, 0.0, 0.0), "off_3p": Vector3(0.008, 0.022, 0.024)},
	"logbook": {"path": "res://assets/models/props_hd/clipboard/clipboard.gltf", "size": 0.22, "rot_3p": Vector3(-0.469, -0.854, 3.139), "rot_fp": Vector3(0.50, 0.0, 0.0), "off_3p": Vector3(0.008, 0.022, 0.024)},
	"pistol": {"path": "res://assets/models/props_hd/service_pistol/service_pistol.gltf", "size": 0.24, "rot_3p": Vector3(-0.002, 0.718, 2.673), "rot_fp": Vector3(0.02, PI * 0.5, 0.0), "off_3p": Vector3(-0.058, 0.025, 0.050)},
	"rifle": {"path": "res://assets/models/props_hd/bolt_action_rifle_7_62/bolt_action_rifle_7_62.gltf", "size": 0.96, "rot_3p": Vector3(-0.22, PI * 0.5, -0.35), "rot_fp": Vector3(0.02, PI * 0.5, 0.0), "off_3p": Vector3(-0.10, 0.10, 0.20)},
}

static var _held_scene_cache: Dictionary = {}

var skeleton: Skeleton3D
var anim_player: AnimationPlayer
var chest_lamp_mount: BoneAttachment3D
var _body_root: Node3D
var _rucksack_mesh: Node3D
var _duffel_mesh: Node3D
var _duffel_anchor: Node3D
var _duffel_sway_phase: float = 0.0
var _has_duffel_visual: bool = false
var _hand_item_mount: Node3D
var _back_rifle_mount: Node3D
var _hair_meshes: Array[MeshInstance3D] = []
var _head_bone_idx: int = -1
var _neck_bone_idx: int = -1
var _upperarm_r_idx: int = -1
var _upperarm_l_idx: int = -1
var _lowerarm_r_idx: int = -1
var _hand_r_idx: int = -1
var _spine_01_idx: int = -1
var _spine_02_idx: int = -1
var _idle_arm_r_poses: Dictionary = {}
var _left_finger_bones: Array[Dictionary] = []
var _right_finger_bones: Array[Dictionary] = []

var _current_clip: String = ""
var _idle_variation_timer: float = 0.0
var _use_look_idle: bool = false
var _crouch_visual: float = 0.0
var _is_first_person: bool = false
var _held_item_id: String = ""
var _flashlight_on_visual: bool = true
var _chest_torch_lens_mat: StandardMaterial3D = null
var _shoulder_lens_anchor: Node3D = null
var _shoulder_torch_node: Node3D = null
var _harness_root: Node3D = null
var _hand_torch_lens_mat: StandardMaterial3D = null
var _move_speed_visual: float = 0.0
var _is_sprinting_visual: bool = false
var _turn_bank_visual: float = 0.0
var _sprint_lean_visual: float = 0.0
var _loco_phase: float = 0.0
var _idle_clip_idx: int = 0
var _cloth_mats: Dictionary = {}
var _headgear_mesh: Node3D = null
var _headgear_mat: StandardMaterial3D = null
var _crampon_nodes: Array[Node3D] = []


func _ready() -> void:
	_assemble_character()


func _process(delta: float) -> void:
	if skeleton != null and _head_bone_idx >= 0:
		if _is_first_person:
			skeleton.set_bone_pose_scale(_head_bone_idx, Vector3(0.001, 0.001, 0.001))
			if _neck_bone_idx >= 0:
				skeleton.set_bone_pose_scale(_neck_bone_idx, Vector3(0.62, 0.22, 0.62))
			# Hide both TP arms whenever FP viewmodel owns hands OR while sprinting so arms never swing across the lens
			var hide_tp_arms: bool = (_held_item_id != "") or _is_sprinting_visual
			var arm_sc: Vector3 = Vector3(0.001, 0.001, 0.001) if hide_tp_arms else Vector3.ONE
			if _upperarm_r_idx >= 0:
				skeleton.set_bone_pose_scale(_upperarm_r_idx, arm_sc)
			if _upperarm_l_idx >= 0:
				skeleton.set_bone_pose_scale(_upperarm_l_idx, arm_sc)
		else:
			skeleton.set_bone_pose_scale(_head_bone_idx, Vector3.ONE)
			if _neck_bone_idx >= 0:
				skeleton.set_bone_pose_scale(_neck_bone_idx, Vector3.ONE)
			if _upperarm_r_idx >= 0:
				skeleton.set_bone_pose_scale(_upperarm_r_idx, Vector3.ONE)
			if _upperarm_l_idx >= 0:
				skeleton.set_bone_pose_scale(_upperarm_l_idx, Vector3.ONE)
	var spd_norm: float = clampf(_move_speed_visual / 4.5, 0.0, 1.25)
	if anim_player != null and _move_speed_visual > 0.2 and _current_clip in ["run", "walk", "crouch_walk", "walk_back"]:
		var clen: float = maxf(0.1, anim_player.current_animation_length)
		_loco_phase = (anim_player.current_animation_position / clen) * TAU
	elif _move_speed_visual > 0.2:
		_loco_phase += delta * (8.6 if _is_sprinting_visual else (5.2 if _crouch_visual > 0.5 else 6.4)) * maxf(0.65, spd_norm)
	else:
		_loco_phase += delta * 1.4
	if _duffel_mesh != null and _duffel_anchor != null:
		var show_duffel: bool = _has_duffel_visual and not (_is_first_person and (_held_item_id != "" or _is_sprinting_visual))
		_duffel_mesh.visible = show_duffel
	if _rucksack_mesh != null and _rucksack_mesh.visible:
		var r_bob: float = absf(sin(_loco_phase)) * (0.032 if _is_sprinting_visual else (0.014 if _move_speed_visual > 0.2 else 0.002))
		var r_tilt: float = sin(_loco_phase * 0.5) * (0.065 if _is_sprinting_visual else (0.032 if _move_speed_visual > 0.2 else 0.004))
		_rucksack_mesh.position = Vector3(0.0, 0.02 + r_bob, -0.105)
		_rucksack_mesh.rotation = Vector3(0.06 + (0.08 if _is_sprinting_visual else 0.0), r_tilt * 0.6, r_tilt)
	if _hand_item_mount != null and _hand_item_mount.visible and _move_speed_visual > 0.2:
		var h_sway: float = sin(_loco_phase) * (0.14 if _is_sprinting_visual else 0.06)
		_hand_item_mount.rotation = Vector3(h_sway, 0.0, h_sway * 0.4)
	elif _hand_item_mount != null:
		_hand_item_mount.rotation = _hand_item_mount.rotation.lerp(Vector3.ZERO, minf(1.0, delta * 8.0))
	if skeleton != null and not _is_first_person:
		if _held_item_id != "" and _held_item_id != "rifle":
			var grip_w: float = 0.28 if (_held_item_id == "compass" or _held_item_id == "usgs_map" or _held_item_id == "logbook") else 1.0
			for fb in _left_finger_bones:
				var bidx: int = int(fb["idx"])
				var rest_q: Quaternion = fb["rest_q"]
				var curl_q: Quaternion = Quaternion(fb["axis"] as Vector3, float(fb["angle"]) * grip_w)
				skeleton.set_bone_pose_rotation(bidx, rest_q * curl_q)
		elif _move_speed_visual > 0.25:
			var run_curl: float = 0.68 if _is_sprinting_visual else 0.36
			for fb in _left_finger_bones:
				var bidx: int = int(fb["idx"])
				var rest_q: Quaternion = fb["rest_q"]
				var curl_q: Quaternion = Quaternion(fb["axis"] as Vector3, float(fb["angle"]) * run_curl)
				skeleton.set_bone_pose_rotation(bidx, rest_q * curl_q)
		if _has_duffel_visual:
			for fb_r in _right_finger_bones:
				var bidx_r: int = int(fb_r["idx"])
				var rest_qr: Quaternion = fb_r["rest_q"]
				var curl_qr: Quaternion = Quaternion(fb_r["axis"] as Vector3, float(fb_r["angle"]) * 0.96)
				skeleton.set_bone_pose_rotation(bidx_r, rest_qr * curl_qr)
	if _shoulder_torch_node != null and is_instance_valid(_shoulder_torch_node):
		# Only ONE flashlight exists on the player: clipped to the shoulder harness ONLY when not held in hand
		_shoulder_torch_node.visible = (not _is_first_person) and (_held_item_id != "flashlight")
	if _harness_root != null and is_instance_valid(_harness_root):
		var show_ruck: bool = (_rucksack_mesh != null and _rucksack_mesh.visible)
		var show_torch: bool = (_shoulder_torch_node != null and _shoulder_torch_node.visible)
		_harness_root.visible = (not _is_first_person) and (show_ruck or show_torch)
	if _chest_torch_lens_mat != null:
		_chest_torch_lens_mat.emission_energy_multiplier = 4.2 if _flashlight_on_visual else 0.0
		_chest_torch_lens_mat.albedo_color = Color(1.0, 0.94, 0.82) if _flashlight_on_visual else Color(0.16, 0.17, 0.18)
	if _hand_torch_lens_mat != null:
		_hand_torch_lens_mat.emission_energy_multiplier = 4.2 if _flashlight_on_visual else 0.0
		_hand_torch_lens_mat.albedo_color = Color(1.0, 0.94, 0.82) if _flashlight_on_visual else Color(0.16, 0.17, 0.18)


func _assemble_character() -> void:
	var body_ps: PackedScene = load(CHAR_BASE + "base_body_anim.glb")
	if body_ps == null:
		push_error("[CharacterRig] Missing base_body_anim.glb")
		return

	var body_inst: Node3D = body_ps.instantiate() as Node3D
	body_inst.name = "CharacterBase"
	body_inst.rotation.y = PI
	add_child(body_inst)
	_body_root = body_inst

	skeleton = _find_node_by_class(body_inst, "Skeleton3D") as Skeleton3D
	anim_player = _find_node_by_class(body_inst, "AnimationPlayer") as AnimationPlayer
	if skeleton == null or anim_player == null:
		push_error("[CharacterRig] Missing Skeleton3D or AnimationPlayer in base_body_anim.glb")
		return

	_find_head_bones()

	var outfit_parts: Array[String] = [
		"clothing_shirt.glb",
		"clothing_jeans.glb",
		"clothing_boots.glb",
		"clothing_jacket.glb",
		"hair_short04.glb"
	]
	for part_file in outfit_parts:
		var ps: PackedScene = load(CHAR_BASE + part_file)
		if ps == null:
			push_warning("[CharacterRig] Missing outfit asset: " + part_file)
			continue
		var inst: Node = ps.instantiate()
		for mi in _collect_meshes(inst):
			var dup: MeshInstance3D = mi.duplicate() as MeshInstance3D
			dup.skin = mi.skin
			dup.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			skeleton.add_child(dup)
			dup.skeleton = NodePath("..")
			if part_file.contains("hair"):
				_hair_meshes.append(dup)
		inst.free()

	_apply_nocturnal_material_tuning(skeleton)
	_configure_animation_loops()
	_capture_arm_hang_poses()
	_attach_chest_flashlight_socket()
	_attach_bag_mounts()
	_attach_gear_visual_sockets()
	_attach_hand_item_socket()
	if not skeleton.skeleton_updated.is_connected(_on_skeleton_updated):
		skeleton.skeleton_updated.connect(_on_skeleton_updated)

	play_locomotion(0.0, true, false, false, 0.0, false)


func _capture_arm_hang_poses() -> void:
	_idle_arm_r_poses.clear()
	if skeleton == null or anim_player == null or not anim_player.has_animation("idle"):
		return
	var idle_a: Animation = anim_player.get_animation("idle")
	if idle_a == null:
		return
	for ti in range(idle_a.get_track_count()):
		if idle_a.track_get_type(ti) != Animation.TYPE_ROTATION_3D:
			continue
		var tp := String(idle_a.track_get_path(ti))
		for bname in ["upperarm_r", "lowerarm_r", "hand_r"]:
			if tp.ends_with(":" + bname):
				var q: Quaternion = idle_a.rotation_track_interpolate(ti, 0.0)
				_idle_arm_r_poses[bname] = q


func _on_skeleton_updated() -> void:
	if skeleton == null:
		return
	if not _is_first_person and _sprint_lean_visual > 0.005:
		if _spine_01_idx >= 0:
			skeleton.set_bone_pose_rotation(_spine_01_idx, skeleton.get_bone_pose_rotation(_spine_01_idx) * Quaternion(Vector3.RIGHT, _sprint_lean_visual * 0.65))
		if _spine_02_idx >= 0:
			skeleton.set_bone_pose_rotation(_spine_02_idx, skeleton.get_bone_pose_rotation(_spine_02_idx) * Quaternion(Vector3.RIGHT, _sprint_lean_visual * 0.50))
	var show_duffel: bool = _has_duffel_visual and _duffel_mesh != null and _duffel_anchor != null and not (_is_first_person and (_held_item_id != "" or _is_sprinting_visual))
	if not show_duffel:
		return
	# Keep carried-duffel arm hanging beside the right hip using the idle clip hang pose (never T/A-pose rest!)
	if _move_speed_visual > 0.2 and not _is_first_person:
		var damp_w: float = 0.82 if _is_sprinting_visual else 0.66
		var carry_swing: float = sin(_loco_phase) * (0.09 if _is_sprinting_visual else 0.05)
		for bname in ["upperarm_r", "lowerarm_r", "hand_r"]:
			var bi: int = _upperarm_r_idx if bname == "upperarm_r" else (_lowerarm_r_idx if bname == "lowerarm_r" else _hand_r_idx)
			if bi >= 0 and _idle_arm_r_poses.has(bname):
				var hang_q: Quaternion = _idle_arm_r_poses[bname]
				var cur_q: Quaternion = skeleton.get_bone_pose_rotation(bi)
				var mod_q: Quaternion = hang_q
				if bname == "upperarm_r":
					mod_q = hang_q * Quaternion.from_euler(Vector3(carry_swing, 0.0, 0.06))
				elif bname == "lowerarm_r":
					mod_q = hang_q * Quaternion.from_euler(Vector3(0.08, 0.0, 0.0))
				skeleton.set_bone_pose_rotation(bi, cur_q.slerp(mod_q, damp_w))
	# Align duffel to gravity after bone transforms evaluate so BoneAttachment3D never flips the bag upright
	var body_y: float = global_rotation.y
	var amp_p: float = 0.012 if _move_speed_visual <= 0.2 else (0.14 if _is_sprinting_visual else 0.07)
	var amp_r: float = 0.008 if _move_speed_visual <= 0.2 else (0.07 if _is_sprinting_visual else 0.03)
	var sway_p: float = sin(_loco_phase) * amp_p
	var sway_r: float = cos(_loco_phase * 0.5) * amp_r
	_duffel_mesh.position = Vector3.ZERO
	_duffel_mesh.global_rotation = Vector3(sway_p, body_y, sway_r)


func _find_head_bones() -> void:
	if skeleton == null:
		return
	for bname in ["head", "Head", "mixamorig_Head", "head_01"]:
		var idx: int = skeleton.find_bone(bname)
		if idx >= 0:
			_head_bone_idx = idx
			break
	if _head_bone_idx < 0:
		for i in range(skeleton.get_bone_count()):
			if skeleton.get_bone_name(i).to_lower().contains("head"):
				_head_bone_idx = i
				break
	for nname in ["neck_01", "neck", "Neck", "mixamorig_Neck"]:
		var nidx: int = skeleton.find_bone(nname)
		if nidx >= 0:
			_neck_bone_idx = nidx
			break
	for rname in ["upperarm_r", "RightArm", "mixamorig_RightArm"]:
		var ridx: int = skeleton.find_bone(rname)
		if ridx >= 0:
			_upperarm_r_idx = ridx
			break
	for lname in ["upperarm_l", "LeftArm", "mixamorig_LeftArm"]:
		var lidx: int = skeleton.find_bone(lname)
		if lidx >= 0:
			_upperarm_l_idx = lidx
			break
	_lowerarm_r_idx = skeleton.find_bone("lowerarm_r")
	_hand_r_idx = skeleton.find_bone("hand_r")
	_spine_01_idx = skeleton.find_bone("spine_01")
	_spine_02_idx = skeleton.find_bone("spine_02")
	_left_finger_bones.clear()
	_right_finger_bones.clear()
	var finger_specs: Array = [
		["index_01_l", Vector3.RIGHT, 0.62], ["index_02_l", Vector3.RIGHT, 0.78], ["index_03_l", Vector3.RIGHT, 0.55],
		["middle_01_l", Vector3.RIGHT, 0.66], ["middle_02_l", Vector3.RIGHT, 0.82], ["middle_03_l", Vector3.RIGHT, 0.58],
		["ring_01_l", Vector3.RIGHT, 0.70], ["ring_02_l", Vector3.RIGHT, 0.84], ["ring_03_l", Vector3.RIGHT, 0.58],
		["pinky_01_l", Vector3.RIGHT, 0.72], ["pinky_02_l", Vector3.RIGHT, 0.82], ["pinky_03_l", Vector3.RIGHT, 0.56],
		["thumb_01_l", Vector3.RIGHT, 0.52], ["thumb_02_l", Vector3.RIGHT, 0.44],
	]
	for fs in finger_specs:
		var bn_l := String(fs[0])
		var fidx: int = skeleton.find_bone(bn_l)
		if fidx >= 0:
			_left_finger_bones.append({
				"idx": fidx,
				"axis": fs[1],
				"angle": float(fs[2]),
				"rest_q": skeleton.get_bone_rest(fidx).basis.get_rotation_quaternion(),
			})
		var bn_r := bn_l.replace("_l", "_r")
		var r_fidx: int = skeleton.find_bone(bn_r)
		if r_fidx >= 0:
			_right_finger_bones.append({
				"idx": r_fidx,
				"axis": fs[1],
				"angle": float(fs[2]),
				"rest_q": skeleton.get_bone_rest(r_fidx).basis.get_rotation_quaternion(),
			})


func set_first_person_mode(enabled: bool) -> void:
	_is_first_person = enabled
	visible = true
	for hm in _hair_meshes:
		if is_instance_valid(hm):
			hm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if enabled else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if _hand_item_mount != null:
		_hand_item_mount.visible = not enabled and _held_item_id != "rifle"
	if _back_rifle_mount != null:
		_back_rifle_mount.visible = (not enabled) and (_held_item_id == "rifle")
	if skeleton != null and _head_bone_idx >= 0:
		skeleton.set_bone_pose_scale(_head_bone_idx, Vector3(0.001, 0.001, 0.001) if enabled else Vector3.ONE)
	if skeleton != null and _neck_bone_idx >= 0:
		skeleton.set_bone_pose_scale(_neck_bone_idx, Vector3(0.62, 0.22, 0.62) if enabled else Vector3.ONE)
	var hide_tp_arms: bool = enabled and ((_held_item_id != "") or _is_sprinting_visual)
	var arm_sc: Vector3 = Vector3(0.001, 0.001, 0.001) if hide_tp_arms else Vector3.ONE
	if skeleton != null and _upperarm_r_idx >= 0:
		skeleton.set_bone_pose_scale(_upperarm_r_idx, arm_sc)
	if skeleton != null and _upperarm_l_idx >= 0:
		skeleton.set_bone_pose_scale(_upperarm_l_idx, arm_sc)
	if _headgear_mesh != null and is_instance_valid(_headgear_mesh):
		_headgear_mesh.visible = (not enabled) and bool(_headgear_mesh.get_meta("has_hat", false))


func clear_held_item() -> void:
	_held_item_id = ""
	_hand_torch_lens_mat = null
	if _hand_item_mount == null:
		return
	for ch in _hand_item_mount.get_children():
		_hand_item_mount.remove_child(ch)
		ch.queue_free()
	if _back_rifle_mount != null:
		for ch in _back_rifle_mount.get_children():
			_back_rifle_mount.remove_child(ch)
			ch.queue_free()
		_back_rifle_mount.visible = false
	_hand_item_mount.position = PALM_MOUNT_LOCAL
	_hand_item_mount.rotation = Vector3.ZERO


func set_held_item(item_id: String, force_reset: bool = true) -> void:
	if not force_reset and _held_item_id == item_id:
		return
	clear_held_item()
	_held_item_id = item_id
	if _hand_item_mount == null or item_id == "":
		return
	var prop: Node3D = build_held_item_mesh(item_id, false)
	if prop != null:
		if item_id == "rifle" and _back_rifle_mount != null:
			# Pivot maps rifle barrel to +Z -> pitch around X by +PI/2 so BARREL points UP (stock down beside pack side!)
			prop.rotation = Vector3(PI * 0.5 - 0.08, 0.0, 0.0)
			_back_rifle_mount.add_child(prop)
			_back_rifle_mount.visible = not _is_first_person
			_hand_item_mount.visible = false
			return
		if item_id == "flashlight":
			_hand_torch_lens_mat = ForestMaterials.build_emissive_material(Color(1.0, 0.94, 0.82), 4.2).duplicate() as StandardMaterial3D
			apply_torch_lens_material(prop, _hand_torch_lens_mat)
		_hand_item_mount.add_child(prop)
		_hand_item_mount.visible = not _is_first_person


static func apply_torch_lens_material(torch_root: Node, lens_mat: StandardMaterial3D) -> void:
	if torch_root == null or lens_mat == null:
		return
	for mi in _collect_meshes_static(torch_root):
		if mi.mesh == null:
			continue
		for s in range(mi.mesh.get_surface_count()):
			var sm := mi.get_active_material(s)
			if sm != null:
				var rname: String = sm.resource_name.to_lower()
				if rname == "signal_flashlight_light" or rname == "vintage_flashlight_glass" or (rname == "signal_flashlight_glass" and mi.name.to_lower() == "signal_flashlight"):
					mi.set_surface_override_material(s, lens_mat)


static func _collect_meshes_static(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if n is MeshInstance3D:
		out.append(n as MeshInstance3D)
	for c in n.get_children():
		out.append_array(_collect_meshes_static(c))
	return out


func get_shoulder_lens_world_pos() -> Vector3:
	if _shoulder_lens_anchor != null and is_instance_valid(_shoulder_lens_anchor):
		return _shoulder_lens_anchor.global_position
	return global_position + Vector3(0.0, 1.38, 0.0)


func get_hand_torch_lens_world_pos() -> Vector3:
	if _hand_item_mount != null and is_instance_valid(_hand_item_mount):
		return _hand_item_mount.global_position
	return global_position + Vector3(0.0, 1.15, 0.0)


static func build_held_item_mesh(item_id: String, for_first_person: bool = false) -> Node3D:
	if item_id == "":
		return null
	var holder := Node3D.new()
	holder.name = "HeldProp_" + item_id

	if item_id == "flare":
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.018; cm.bottom_radius = 0.020; cm.height = 0.22
		mi.mesh = cm
		mi.material_override = ForestMaterials.build_emissive_material(Color(0.95, 0.16, 0.10), 1.4)
		holder.add_child(mi)
		return holder

	if not HELD_MODEL_SPECS.has(item_id):
		return null

	var spec: Dictionary = HELD_MODEL_SPECS[item_id]
	var path: String = String(spec["path"])
	var ps: PackedScene = _held_scene_cache.get(path, null) as PackedScene
	if ps == null:
		ps = ResourceLoader.load(path) as PackedScene
		if ps != null:
			_held_scene_cache[path] = ps
	if ps == null:
		return null

	var inst: Node3D = ps.instantiate() as Node3D
	if inst == null:
		return null

	_strip_physics_nodes(inst)
	if item_id == "flashlight" and for_first_person:
		for sub_n in inst.find_children("*", "Node", true, false):
			if String(sub_n.name).to_lower().contains("clip"):
				if sub_n.get_parent() != null:
					sub_n.get_parent().remove_child(sub_n)
				sub_n.free()
	if item_id == "ration" and not for_first_person:
		for sub_n in inst.find_children("*", "Node", true, false):
			var sn := String(sub_n.name).to_lower()
			if sn.contains("can_fish") or sn.contains("can_cond"):
				if sub_n.get_parent() != null:
					sub_n.get_parent().remove_child(sub_n)
				sub_n.free()
	if item_id == "radio" and not for_first_person:
		for sub_n in inst.find_children("*", "Node", true, false):
			var sn := String(sub_n.name).to_lower()
			if sn.contains("cable") or sn.contains("morse") or sn.contains("microphone") or sn.contains("speaker") or sn.contains("plug") or sn.contains("antenna"):
				if sub_n.get_parent() != null:
					sub_n.get_parent().remove_child(sub_n)
				sub_n.free()
	if item_id == "pistol":
		for sub_n in inst.find_children("*", "Node", true, false):
			var sn := String(sub_n.name).to_lower()
			if sn.ends_with("_b") or sn.contains("magazine") or sn.contains("bullet"):
				if sub_n.get_parent() != null:
					sub_n.get_parent().remove_child(sub_n)
				sub_n.free()
		for mi in _collect_meshes_static(inst):
			if mi.mesh == null:
				continue
			for s in range(mi.mesh.get_surface_count()):
				var sm := mi.get_active_material(s)
				if sm is StandardMaterial3D:
					var m := (sm as StandardMaterial3D).duplicate() as StandardMaterial3D
					m.roughness = maxf(m.roughness, 0.48)
					m.metallic = minf(m.metallic, 0.65)
					m.metallic_specular = minf(m.metallic_specular, 0.28)
					m.clearcoat_enabled = false
					mi.set_surface_override_material(s, m)

	# Wrap in a pivot so hierarchical glTF child transforms are centered accurately in the palm
	var pivot := Node3D.new()
	pivot.name = "Pivot"
	pivot.add_child(inst)
	holder.add_child(pivot)

	_normalize_prop_hierarchy(inst, pivot, float(spec.get("size", 0.22)))
	# Attach real geometric sockets directly to the weapon/torch mesh so muzzle flashes, tracers & beams NEVER detach!
	if item_id == "rifle":
		var mzk := Marker3D.new()
		mzk.name = "MuzzleSocket"
		mzk.position = Vector3(0.595, 0.042, 0.0)
		inst.add_child(mzk)
	elif item_id == "pistol":
		var mzk := Marker3D.new()
		mzk.name = "MuzzleSocket"
		mzk.position = Vector3(0.175, 0.068, 0.0)
		inst.add_child(mzk)
	elif item_id == "flashlight":
		var lsk := Marker3D.new()
		lsk.name = "TorchLensSocket"
		lsk.position = Vector3(0.0, 0.106, 0.155)
		inst.add_child(lsk)
	pivot.rotation = spec.get("rot_fp" if for_first_person else "rot_3p", Vector3.ZERO)
	if not for_first_person:
		pivot.position += spec.get("off_3p", Vector3.ZERO)
	return holder


static func _strip_physics_nodes(node: Node) -> void:
	for ch in node.get_children():
		if ch is CollisionObject3D or ch is CollisionShape3D:
			node.remove_child(ch)
			ch.queue_free()
		else:
			_strip_physics_nodes(ch)


static func _normalize_prop_hierarchy(inst: Node3D, pivot: Node3D, target_extent: float) -> void:
	var has_box: bool = false
	var combined := AABB()
	var stack: Array = [[inst, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var pair: Array = stack.pop_back()
		var n: Node = pair[0] as Node
		var xf: Transform3D = pair[1] as Transform3D
		if n is Node3D and n != inst:
			xf = xf * (n as Node3D).transform
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if mi.mesh != null:
				var lb: AABB = mi.mesh.get_aabb()
				var tb: AABB = xf * lb
				if not has_box:
					combined = tb
					has_box = true
				else:
					combined = combined.merge(tb)
		for ch in n.get_children():
			stack.append([ch, xf])

	if not has_box:
		return
	var max_dim: float = maxf(0.001, maxf(combined.size.x, maxf(combined.size.y, combined.size.z)))
	var s: float = target_extent / max_dim
	inst.scale = Vector3.ONE * s
	inst.position = -combined.get_center() * s


func _attach_hand_item_socket() -> void:
	if skeleton == null:
		return
	# Strictly bind held items to LEFT hand so right-hand DuffelMount NEVER overlaps
	var bone_name: String = ""
	for cand in ["hand_l", "Hand_L", "mixamorig_LeftHand", "hand.L", "left_hand"]:
		if skeleton.find_bone(cand) >= 0:
			bone_name = cand
			break
	if bone_name == "":
		for i in range(skeleton.get_bone_count()):
			var bn: String = skeleton.get_bone_name(i)
			var low: String = bn.to_lower()
			if low.contains("hand") and (low.ends_with("_l") or low.ends_with(".l") or low.contains("left")):
				bone_name = bn
				break
	if bone_name == "":
		return

	var attach := BoneAttachment3D.new()
	attach.name = "HeldItemSocket_L"
	attach.bone_name = bone_name
	skeleton.add_child(attach)

	_hand_item_mount = Node3D.new()
	_hand_item_mount.name = "HeldItemMount"
	_hand_item_mount.position = PALM_MOUNT_LOCAL
	attach.add_child(_hand_item_mount)


func set_flashlight_visual_state(is_on: bool) -> void:
	_flashlight_on_visual = is_on


func update_locomotion(
	delta: float,
	horiz_speed: float,
	is_grounded: bool,
	is_sprinting: bool,
	vel_y: float,
	is_crouching: bool = false,
	local_move: Vector2 = Vector2.ZERO,
	turn_rate: float = 0.0
) -> void:
	_move_speed_visual = horiz_speed
	_is_sprinting_visual = is_sprinting
	if anim_player == null:
		return

	if horiz_speed < 0.2 and is_grounded:
		_idle_variation_timer += delta
		if _idle_variation_timer > 6.5:
			_idle_variation_timer = 0.0
			_idle_clip_idx = (_idle_clip_idx + 1) % 4
			_use_look_idle = (_idle_clip_idx == 2)
	else:
		_idle_variation_timer = 0.0
		_use_look_idle = false

	_crouch_visual = lerpf(_crouch_visual, 1.0 if (is_crouching and is_grounded) else 0.0, minf(1.0, 12.0 * delta))
	var tgt_bank: float = clampf(-turn_rate * 0.055, -0.09, 0.09) if (not _is_first_person and horiz_speed > 0.6) else 0.0
	var tgt_lean: float = (0.095 if is_sprinting else 0.025) if (not _is_first_person and horiz_speed > 0.6 and not is_crouching) else 0.0
	_turn_bank_visual = lerpf(_turn_bank_visual, tgt_bank, minf(1.0, 8.0 * delta))
	_sprint_lean_visual = lerpf(_sprint_lean_visual, tgt_lean, minf(1.0, 7.0 * delta))
	if _body_root != null:
		var has_native_crouch: bool = anim_player.has_animation("crouch_walk") or anim_player.has_animation("crouch_idle")
		if not has_native_crouch:
			_body_root.scale = Vector3(1.0, lerpf(1.0, 0.74, _crouch_visual), 1.0)
			# Body faces +Z locally before rotation.y = PI, so +X pitches FORWARD into the sprint!
			_body_root.rotation = Vector3(lerpf(0.0, 0.14, _crouch_visual) + _sprint_lean_visual * 0.52, PI, -_turn_bank_visual)
		else:
			_body_root.scale = Vector3.ONE
			_body_root.rotation = Vector3(_sprint_lean_visual * 0.52, PI, -_turn_bank_visual)

	play_locomotion(horiz_speed, is_grounded, is_sprinting, _use_look_idle, vel_y, is_crouching, local_move)


func play_locomotion(
	horiz_speed: float,
	is_grounded: bool,
	is_sprinting: bool,
	look_around: bool,
	vel_y: float,
	is_crouching: bool = false,
	local_move: Vector2 = Vector2.ZERO
) -> void:
	if anim_player == null:
		return

	var target: String = "idle"
	var speed_scale: float = 1.0
	var blend: float = 0.22

	if not is_grounded:
		if vel_y > 1.2 and _current_clip != "fall":
			target = "jump"
			blend = 0.10
		else:
			target = "fall"
			blend = 0.18
	elif is_crouching:
		if horiz_speed > 0.18:
			target = "crouch_walk" if anim_player.has_animation("crouch_walk") else "walk"
			speed_scale = clampf(horiz_speed / 1.44, 0.52, 0.92)
			blend = 0.22
		else:
			target = "crouch_idle" if anim_player.has_animation("crouch_idle") else "idle"
			blend = 0.28
	elif horiz_speed > 2.45 or (is_sprinting and horiz_speed > 1.5):
		target = "run"
		# Balanced cadence matched to 3.55 m/s sprint speed without frantic cartoon leg churn
		speed_scale = clampf(horiz_speed / 2.38, 0.85, 1.52)
		blend = 0.20
	elif horiz_speed > 0.20:
		# Directional clips when moving backwards or sideways in FP / strafe
		if local_move.length_squared() > 0.04:
			if absf(local_move.x) > absf(local_move.y) * 1.25:
				target = "strafe_right" if local_move.x > 0.0 else "strafe_left"
				speed_scale = clampf(horiz_speed / 0.88, 0.78, 1.80)
			elif local_move.y > 0.25:
				target = "walk_back"
				speed_scale = clampf(horiz_speed / 1.02, 0.72, 1.65)
			else:
				target = "walk"
				speed_scale = clampf(horiz_speed / 1.44, 0.68, 1.55)
		else:
			target = "walk"
			speed_scale = clampf(horiz_speed / 1.44, 0.68, 1.55)
		blend = 0.20
	else:
		var idles: Array[String] = ["idle", "idle_breathe", "idle_look", "idle_fidget"]
		var chosen: String = "idle_look" if look_around else idles[_idle_clip_idx % idles.size()]
		target = chosen if anim_player.has_animation(chosen) else "idle"
		blend = 0.42

	if not anim_player.has_animation(target):
		target = "idle"

	if _current_clip != target:
		anim_player.play(target, blend, 1.0)
		_current_clip = target
	anim_player.speed_scale = speed_scale


func play_land_impact() -> void:
	if anim_player != null and anim_player.has_animation("land"):
		anim_player.play("land", 0.08, 1.35)
		_current_clip = "land"


func _configure_animation_loops() -> void:
	for anim_name in LOOPING_CLIPS:
		if anim_player.has_animation(anim_name):
			var anim: Animation = anim_player.get_animation(anim_name)
			if anim != null:
				anim.loop_mode = Animation.LOOP_LINEAR


func _sample_jacket_surface_z(jverts: PackedVector3Array, target_x: float, target_y: float, front_side: bool, fallback_z: float) -> float:
	var vals: Array[float] = []
	for v in jverts:
		if absf(v.x - target_x) <= 0.032 and absf(v.y - target_y) <= 0.030:
			if front_side and v.z >= 0.0:
				vals.append(v.z)
			elif (not front_side) and v.z <= 0.0:
				vals.append(v.z)
	if vals.is_empty():
		return fallback_z
	vals.sort()
	# Use 75th percentile (outer fabric contour without collar/seam outliers)
	var pick_idx: int = clampi(int(float(vals.size() - 1) * (0.75 if front_side else 0.25)), 0, vals.size() - 1)
	return vals[pick_idx]


func _sample_jacket_shoulder_y(jverts: PackedVector3Array, target_x: float, target_z: float, fallback_y: float) -> float:
	var vals: Array[float] = []
	for v in jverts:
		if v.y >= 1.32 and absf(v.x - target_x) <= 0.024 and absf(v.z - target_z) <= 0.026:
			vals.append(v.y)
	if vals.is_empty():
		return fallback_y
	vals.sort()
	var pick_idx: int = clampi(int(float(vals.size() - 1) * 0.72), 0, vals.size() - 1)
	return vals[pick_idx]


func _build_ribbon_mesh(pts: Array[Vector3], width: float, thick: float, mat: Material) -> MeshInstance3D:
	var n: int = pts.size()
	if n < 2:
		return null
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = width * 0.5
	var ht: float = thick * 0.5
	var rings: Array = []
	for i in range(n):
		var p_prev: Vector3 = pts[maxi(0, i - 1)]
		var p_next: Vector3 = pts[mini(n - 1, i + 1)]
		var tang: Vector3 = (p_next - p_prev).normalized()
		var side: Vector3 = Vector3.RIGHT
		if absf(tang.dot(side)) > 0.88:
			side = Vector3.FORWARD
		var out_n: Vector3 = side.cross(tang).normalized()
		side = tang.cross(out_n).normalized()
		var p: Vector3 = pts[i]
		rings.append([
			p - side * hw + out_n * ht,
			p + side * hw + out_n * ht,
			p + side * hw - out_n * ht,
			p - side * hw - out_n * ht,
		])
	for i in range(n - 1):
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		for f in range(4):
			var fn: int = (f + 1) % 4
			st.add_vertex(r0[f]); st.add_vertex(r1[f]); st.add_vertex(r1[fn])
			st.add_vertex(r0[f]); st.add_vertex(r1[fn]); st.add_vertex(r0[fn])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	return mi


func _add_strap_segment(parent: Node3D, a: Vector3, b: Vector3, width: float, thick: float, mat: Material) -> void:
	var seg: Vector3 = b - a
	var seg_len: float = seg.length()
	if seg_len < 0.004:
		return
	var mid: Vector3 = (a + b) * 0.5
	var y_dir: Vector3 = seg / seg_len
	var x_dir: Vector3 = Vector3.RIGHT
	if absf(y_dir.dot(x_dir)) > 0.92:
		x_dir = Vector3.UP
	var z_dir: Vector3 = x_dir.cross(y_dir).normalized()
	x_dir = y_dir.cross(z_dir).normalized()
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(width, seg_len + 0.008, thick)
	mi.mesh = bm
	mi.material_override = mat
	mi.transform = Transform3D(Basis(x_dir, y_dir, z_dir), mid)
	parent.add_child(mi)


func _attach_chest_flashlight_socket() -> void:
	if skeleton == null:
		return
	var bone_idx: int = skeleton.find_bone("spine_03")
	if bone_idx < 0:
		return

	var spine_ba := BoneAttachment3D.new()
	spine_ba.name = "TorsoHarnessSocket"
	spine_ba.bone_name = "spine_03"
	skeleton.add_child(spine_ba)

	_harness_root = Node3D.new()
	_harness_root.name = "ShoulderHarness"
	spine_ba.add_child(_harness_root)

	# Sample Cloth_jacket vertices directly so BOTH nylon straps and the shoulder torch clamp hug
	# the exact outer surface (+0.008m clearance) with ZERO clipping inside the chest or floating gaps!
	var jverts := PackedVector3Array()
	var jps: PackedScene = ResourceLoader.load(CHAR_BASE + "clothing_jacket.glb") as PackedScene
	if jps != null:
		var jinst: Node3D = jps.instantiate() as Node3D
		for jmi in _collect_meshes(jinst):
			if jmi.name == "Cloth_jacket" and jmi.mesh != null:
				jverts = jmi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				break
		jinst.free()

	var spine_inv: Transform3D = skeleton.get_bone_global_rest(bone_idx).affine_inverse()
	var strap_mat := StandardMaterial3D.new()
	strap_mat.albedo_color = Color(0.08, 0.085, 0.08, 1.0)
	strap_mat.roughness = 0.88
	var metal_mat := ForestMaterials.build_dark_metal_material(Color(0.24, 0.25, 0.26), 0.38, 0.82)

	for side_sign in [-1.0, 1.0]:
		var sx: float = side_sign * 0.118
		var pts_model: Array[Vector3] = [
			# Pack back top anchor -> smoothly over shoulder fabric -> down front chest -> tucked under arm to pack base!
			Vector3(sx, 1.05, _sample_jacket_surface_z(jverts, sx, 1.05, false, -0.104) - 0.004),
			Vector3(sx, 1.18, _sample_jacket_surface_z(jverts, sx, 1.18, false, -0.105) - 0.004),
			Vector3(sx, 1.30, _sample_jacket_surface_z(jverts, sx, 1.30, false, -0.102) - 0.003),
			Vector3(sx, 1.375, _sample_jacket_surface_z(jverts, sx, 1.375, false, -0.082) - 0.002),
			Vector3(sx, _sample_jacket_shoulder_y(jverts, sx, -0.035, 1.425) + 0.003, -0.035),
			Vector3(sx, _sample_jacket_shoulder_y(jverts, sx, 0.020, 1.422) + 0.003, 0.020),
			Vector3(sx, 1.39, _sample_jacket_surface_z(jverts, sx, 1.39, true, 0.095) + 0.003),
			Vector3(sx, 1.32, _sample_jacket_surface_z(jverts, sx, 1.32, true, 0.128) + 0.004),
			Vector3(sx, 1.24, _sample_jacket_surface_z(jverts, sx, 1.24, true, 0.160) + 0.004),
			Vector3(sx, 1.14, _sample_jacket_surface_z(jverts, sx, 1.14, true, 0.168) + 0.003),
			# Curve snugly along lower side directly into rucksack lower frame (tucked inside pack edge)
			Vector3(side_sign * 0.132, 1.06, 0.112),
			Vector3(side_sign * 0.132, 1.03, 0.010),
			Vector3(side_sign * 0.118, 1.03, -0.075),
			Vector3(sx * 0.80, 1.04, -0.118),
		]
		var pts_local: Array[Vector3] = []
		for pm in pts_model:
			pts_local.append(spine_inv * pm)
		var ribbon := _build_ribbon_mesh(pts_local, 0.036, 0.008, strap_mat)
		if ribbon != null:
			_harness_root.add_child(ribbon)

	# Horizontal sternum strap + steel quick-release buckle connecting the two shoulder straps at y = 1.28
	var stern_z: float = maxf(_sample_jacket_surface_z(jverts, -0.118, 1.28, true, 0.144), _sample_jacket_surface_z(jverts, 0.118, 1.28, true, 0.144)) + 0.008
	var st_l: Vector3 = spine_inv * Vector3(-0.118, 1.28, stern_z)
	var st_r: Vector3 = spine_inv * Vector3(0.118, 1.28, stern_z)
	_add_strap_segment(_harness_root, st_l, st_r, 0.022, 0.007, strap_mat)
	var buckle := MeshInstance3D.new()
	var bbm := BoxMesh.new(); bbm.size = Vector3(0.034, 0.028, 0.012)
	buckle.mesh = bbm; buckle.material_override = metal_mat
	buckle.position = (st_l + st_r) * 0.5 + Vector3(0.0, 0.0, 0.004)
	_harness_root.add_child(buckle)

	# Shoulder-strap torch mount clamp seated flush on the RIGHT shoulder strap surface (+Z front)
	var mount_y: float = 1.320
	var mount_x: float = -0.118
	var mount_z: float = _sample_jacket_surface_z(jverts, mount_x, mount_y, true, 0.128) - 0.006
	var mount_local: Vector3 = spine_inv * Vector3(mount_x, mount_y, mount_z)

	var torch_root := Node3D.new()
	torch_root.name = "ShoulderTorchSocket"
	torch_root.position = mount_local
	spine_ba.add_child(torch_root)
	chest_lamp_mount = spine_ba

	# Metal retaining cradle clasping the nylon strap
	var cradle := MeshInstance3D.new()
	var cbm := BoxMesh.new(); cbm.size = Vector3(0.048, 0.042, 0.014)
	cradle.mesh = cbm; cradle.material_override = metal_mat
	cradle.position = Vector3(0.0, 0.0, 0.002)
	torch_root.add_child(cradle)

	# Mount box lantern flush against the cradle (rear AABB at -0.153 * 0.28 = -0.043m)
	_chest_torch_lens_mat = ForestMaterials.build_emissive_material(Color(1.0, 0.94, 0.82), 4.2).duplicate() as StandardMaterial3D
	var tps: PackedScene = ResourceLoader.load("res://assets/models/props_hd/vintage_flashlight/vintage_flashlight.gltf") as PackedScene
	if tps != null:
		var stowed_torch: Node3D = tps.instantiate() as Node3D
		stowed_torch.name = "StowedFieldLantern"
		stowed_torch.position = Vector3(0.0, -0.020, 0.008)
		stowed_torch.scale = Vector3.ONE * 0.28
		apply_torch_lens_material(stowed_torch, _chest_torch_lens_mat)
		torch_root.add_child(stowed_torch)

	_shoulder_lens_anchor = Node3D.new()
	_shoulder_lens_anchor.name = "ShoulderLensOrigin"
	_shoulder_lens_anchor.position = Vector3(0.0, 0.008, 0.052)
	torch_root.add_child(_shoulder_lens_anchor)

	# Store torch_root visibility node via bone-attachment lookup cleanly
	_shoulder_torch_node = torch_root
	torch_root.visible = false


func _attach_bag_mounts() -> void:
	if skeleton == null:
		return
	var leather_tex: Texture2D = DetourUITheme.tex(DetourUITheme.TEX_LEATHER)
	var pack_mat := StandardMaterial3D.new()
	pack_mat.albedo_texture = leather_tex
	pack_mat.albedo_color = Color(0.15, 0.18, 0.13, 1.0)
	pack_mat.roughness = 0.76
	var bedroll_mat := ForestMaterials.build_canvas_material(Color(0.24, 0.25, 0.20))
	var strap_mat := ForestMaterials.build_dark_metal_material(Color(0.32, 0.27, 0.18), 0.42, 0.75)

	if skeleton.find_bone("spine_03") >= 0:
		var spine_attach := BoneAttachment3D.new()
		spine_attach.name = "RucksackMount"
		spine_attach.bone_name = "spine_03"
		skeleton.add_child(spine_attach)

		# Flush against measured Cloth_jacket mid-back (-0.119m model Z).
		# Uses trimmed CC0 2K-PBR tactical_pack.glb (rigid straps stripped so custom shoulder harness flows cleanly out of back panel).
		var spine_inv_r: Transform3D = skeleton.get_bone_global_rest(skeleton.find_bone("spine_03")).affine_inverse()
		_back_rifle_mount = Node3D.new()
		_back_rifle_mount.name = "BackRifleSlingMount"
		# Measured pack outer bounds: X=[-0.146..+0.146], rear Z=-0.282 -> tuck cleanly flush against OUTER webbing edge!
		_back_rifle_mount.position = spine_inv_r * Vector3(0.172, 1.18, -0.155)
		_back_rifle_mount.rotation = Vector3(0.0, 0.0, -0.06)
		_back_rifle_mount.visible = false
		spine_attach.add_child(_back_rifle_mount)
		_rucksack_mesh = Node3D.new()
		_rucksack_mesh.position = spine_inv_r * Vector3(0.0, 1.17, -0.128)
		_rucksack_mesh.rotation = Vector3(0.012, 0.0, 0.0)
		spine_attach.add_child(_rucksack_mesh)

		var pack_ps: PackedScene = ResourceLoader.load("res://assets/models/props_hd/tactical_pack/tactical_pack.glb") as PackedScene
		if pack_ps != null:
			var pack_inst: Node3D = pack_ps.instantiate() as Node3D
			pack_inst.name = "TacticalPackHD"
			pack_inst.scale = Vector3(0.24, 0.23, 0.24)
			pack_inst.rotation.y = PI
			for pmi in _collect_meshes(pack_inst):
				pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				if pmi.mesh != null:
					for s in range(pmi.mesh.get_surface_count()):
						var src_pm := pmi.get_active_material(s)
						if src_pm is StandardMaterial3D:
							var pmat := (src_pm as StandardMaterial3D).duplicate() as StandardMaterial3D
							pmat.metallic = 0.0
							pmat.roughness = 0.88
							pmat.metallic_specular = 0.14
							pmat.clearcoat_enabled = false
							pmi.set_surface_override_material(s, pmat)
			_rucksack_mesh.add_child(pack_inst)
		else:
			var main_body := MeshInstance3D.new()
			var cm := CapsuleMesh.new(); cm.radius = 0.105; cm.height = 0.34; cm.radial_segments = 12
			main_body.mesh = cm; main_body.scale = Vector3(1.10, 1.0, 0.56); main_body.material_override = pack_mat
			_rucksack_mesh.add_child(main_body)

	if skeleton.find_bone("hand_r") >= 0:
		var hand_attach := BoneAttachment3D.new()
		hand_attach.name = "DuffelMount"
		hand_attach.bone_name = "hand_r"
		skeleton.add_child(hand_attach)

		_duffel_anchor = Node3D.new()
		_duffel_anchor.name = "DuffelAnchor"
		_duffel_anchor.position = Vector3(0.02, 0.075, 0.0)
		hand_attach.add_child(_duffel_anchor)

		# Parent directly under DuffelAnchor so hand position never lags 1 frame behind sprint velocity
		_duffel_mesh = Node3D.new()
		_duffel_mesh.name = "HeldDuffelBag"
		_duffel_anchor.add_child(_duffel_mesh)

		var d_mat := StandardMaterial3D.new()
		d_mat.albedo_texture = leather_tex
		d_mat.albedo_color = Color(0.24, 0.27, 0.20, 1.0)
		d_mat.roughness = 0.88
		var d_nor := ResourceLoader.load("res://assets/textures/rough_linen/rough_linen_nor_gl.png") as Texture2D
		if d_nor != null:
			d_mat.normal_enabled = true
			d_mat.normal_texture = d_nor
			d_mat.normal_scale = 0.85
			d_mat.uv1_scale = Vector3(3.0, 3.0, 3.0)
		var d_trim := StandardMaterial3D.new()
		d_trim.albedo_color = Color(0.11, 0.09, 0.08, 1.0)
		d_trim.roughness = 0.72
		var d_brass := StandardMaterial3D.new()
		d_brass.albedo_color = Color(0.62, 0.48, 0.22, 1.0)
		d_brass.metallic = 0.82
		d_brass.roughness = 0.34

		var d_body := MeshInstance3D.new()
		var dcm := CylinderMesh.new(); dcm.top_radius = 0.086; dcm.bottom_radius = 0.086; dcm.height = 0.36; dcm.radial_segments = 16
		d_body.mesh = dcm
		d_body.rotation.x = PI * 0.5
		d_body.position = Vector3(0.05, -0.17, 0.0)
		d_body.scale = Vector3(0.92, 1.0, 0.96)
		d_body.material_override = d_mat
		_duffel_mesh.add_child(d_body)

		for ez in [-0.18, 0.18]:
			var cap := MeshInstance3D.new()
			var ecm := SphereMesh.new(); ecm.radius = 0.086; ecm.height = 0.09; ecm.radial_segments = 16; ecm.rings = 8
			cap.mesh = ecm
			cap.rotation.x = PI * 0.5
			cap.position = Vector3(0.05, -0.17, ez)
			cap.scale = Vector3(0.92, 0.55, 0.96)
			cap.material_override = d_trim
			_duffel_mesh.add_child(cap)

		var zip_strip := MeshInstance3D.new()
		var zbm := BoxMesh.new(); zbm.size = Vector3(0.014, 0.008, 0.34)
		zip_strip.mesh = zbm
		zip_strip.position = Vector3(0.05, -0.087, 0.0)
		zip_strip.material_override = d_brass
		_duffel_mesh.add_child(zip_strip)

		var pocket := MeshInstance3D.new()
		var pbm := BoxMesh.new(); pbm.size = Vector3(0.024, 0.085, 0.16)
		pocket.mesh = pbm
		pocket.position = Vector3(0.128, -0.175, 0.0)
		pocket.material_override = d_mat
		_duffel_mesh.add_child(pocket)

		for sz in [-0.11, 0.11]:
			var cinch := MeshInstance3D.new()
			var c_mesh := CylinderMesh.new(); c_mesh.top_radius = 0.091; c_mesh.bottom_radius = 0.091; c_mesh.height = 0.026; c_mesh.radial_segments = 16
			cinch.mesh = c_mesh
			cinch.rotation.x = PI * 0.5
			cinch.position = Vector3(0.05, -0.17, sz)
			cinch.scale = Vector3(0.93, 1.0, 0.97)
			cinch.material_override = d_trim
			_duffel_mesh.add_child(cinch)
			# Twin vertical webbed handle straps rising straight into the player's curled fingers
			var h_strap := MeshInstance3D.new()
			var hs_mesh := BoxMesh.new(); hs_mesh.size = Vector3(0.020, 0.13, 0.014)
			h_strap.mesh = hs_mesh
			h_strap.position = Vector3(0.03, -0.065, sz * 0.65)
			h_strap.rotation.x = -0.35 if sz > 0.0 else 0.35
			h_strap.material_override = d_trim
			_duffel_mesh.add_child(h_strap)

		var grip := MeshInstance3D.new()
		var g_mesh := BoxMesh.new(); g_mesh.size = Vector3(0.028, 0.022, 0.11)
		grip.mesh = g_mesh
		grip.position = Vector3(0.01, -0.005, 0.0)
		grip.material_override = strap_mat
		_duffel_mesh.add_child(grip)


func set_bag_visuals(has_ruck: bool, has_duffel: bool) -> void:
	_has_duffel_visual = has_duffel
	if _rucksack_mesh != null:
		_rucksack_mesh.visible = has_ruck
	if _duffel_mesh != null:
		_duffel_mesh.visible = has_duffel and not (_is_first_person and (_held_item_id != "" or _is_sprinting_visual))


func _apply_nocturnal_material_tuning(skel: Skeleton3D) -> void:
	var overrides: Dictionary = {
		"Cloth_jacket": {"tint": Color(0.24, 0.30, 0.24, 1.0), "rough": 0.54},
		"Cloth_shirt": {"tint": Color(0.40, 0.43, 0.46, 1.0), "rough": 0.85},
		"Cloth_jeans": {"tint": Color(0.22, 0.28, 0.38, 1.0), "rough": 0.78},
		"Cloth_boots": {"tint": Color(0.18, 0.14, 0.11, 1.0), "rough": 0.44},
		"Hair_short04": {"tint": Color(0.24, 0.18, 0.13, 1.0), "rough": 0.72}
	}
	for mi in _collect_meshes(skel):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if mi.mesh == null:
			continue
		for s in range(mi.mesh.get_surface_count()):
			var src: Material = mi.get_active_material(s)
			if not (src is StandardMaterial3D):
				continue
			var mat: StandardMaterial3D = src.duplicate() as StandardMaterial3D
			var mname: String = str(mi.name)
			if overrides.has(mname):
				var cfg: Dictionary = overrides[mname]
				mat.albedo_color = cfg["tint"]
				mat.roughness = float(cfg["rough"])
			elif str(mat.resource_name).begins_with("Skin"):
				mat.albedo_color = Color(0.92, 0.75, 0.65, 1.0)
				mat.roughness = 0.62
			mi.set_surface_override_material(s, mat)
			if overrides.has(mname):
				if not _cloth_mats.has(mname):
					_cloth_mats[mname] = []
				(_cloth_mats[mname] as Array).append(mat)


func _find_node_by_class(n: Node, cls_name: String) -> Node:
	if n.get_class() == cls_name:
		return n
	for c in n.get_children():
		var f: Node = _find_node_by_class(c, cls_name)
		if f != null:
			return f
	return null


func _collect_meshes(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if n is MeshInstance3D:
		out.append(n as MeshInstance3D)
	for c in n.get_children():
		out.append_array(_collect_meshes(c))
	return out


func _attach_gear_visual_sockets() -> void:
	if skeleton == null:
		return
	var head_idx: int = _head_bone_idx
	if head_idx < 0:
		for candidate in ["head", "Head", "mixamorig:Head"]:
			head_idx = skeleton.find_bone(candidate)
			if head_idx >= 0:
				break
	if head_idx >= 0:
		var ba_h := BoneAttachment3D.new()
		ba_h.name = "HeadgearMount"
		ba_h.bone_idx = head_idx
		skeleton.add_child(ba_h)
		# Sculpted low-profile ribbed knit watch-cap fitted strictly to measured head skull bounds:
		# head-bone local skull: half_x=0.071, half_z=0.096 (ctr_z=+0.004), crown_y=+0.145
		var hat_root := Node3D.new()
		hat_root.name = "WatchCapRoot"
		hat_root.position = Vector3(0.0, 0.068, 0.002)
		hat_root.rotation = Vector3(-0.10, 0.0, 0.0)
		hat_root.scale = Vector3(0.91, 1.02, 0.93)
		hat_root.set_meta("has_hat", true)
		hat_root.visible = not _is_first_person
		ba_h.add_child(hat_root)

		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = Color(0.18, 0.20, 0.16, 1.0)
		cmat.roughness = 0.96
		cmat.metallic = 0.0
		cmat.metallic_specular = 0.06
		cmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		# Subtle vertical knit ribbing texture so close-ups read as wool instead of plastic/rubber
		var rimg := Image.create(64, 16, false, Image.FORMAT_RGBA8)
		for rx in range(64):
			var wv: float = 0.5 + 0.5 * cos(float(rx) * TAU * 20.0 / 64.0)
			var shade: float = lerpf(0.76, 1.0, wv)
			for ry in range(16):
				rimg.set_pixel(rx, ry, Color(shade, shade, shade, 1.0))
		cmat.albedo_texture = ImageTexture.create_from_image(rimg)
		_headgear_mat = cmat

		# Profile rings: [y_offset, rx, rz] — encloses hair_short04 smoothly with cuffed brim & crease
		var rings: Array = [
			[0.000, 0.082, 0.106],
			[0.006, 0.090, 0.115],
			[0.017, 0.092, 0.117],
			[0.029, 0.090, 0.115],
			[0.034, 0.085, 0.109], # cuff fold crease
			[0.040, 0.087, 0.111],
			[0.052, 0.083, 0.106],
			[0.064, 0.072, 0.091],
			[0.074, 0.050, 0.064],
			[0.081, 0.022, 0.028],
			[0.084, 0.001, 0.001],
		]
		var segs: int = 28
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for ri in range(rings.size() - 1):
			var r0: Array = rings[ri]
			var r1: Array = rings[ri + 1]
			var v0: float = float(ri) / float(rings.size() - 1)
			var v1: float = float(ri + 1) / float(rings.size() - 1)
			for si in range(segs):
				var a0: float = TAU * float(si) / float(segs)
				var a1: float = TAU * float(si + 1) / float(segs)
				var u0: float = float(si) / float(segs)
				var u1: float = float(si + 1) / float(segs)
				var p00 := Vector3(cos(a0) * float(r0[1]), float(r0[0]), sin(a0) * float(r0[2]))
				var p10 := Vector3(cos(a1) * float(r0[1]), float(r0[0]), sin(a1) * float(r0[2]))
				var p01 := Vector3(cos(a0) * float(r1[1]), float(r1[0]), sin(a0) * float(r1[2]))
				var p11 := Vector3(cos(a1) * float(r1[1]), float(r1[0]), sin(a1) * float(r1[2]))
				# Outward-facing CCW winding in Godot
				st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
				st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
				st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
				st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
				st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
				st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
		st.generate_normals()
		var cap_mi := MeshInstance3D.new()
		cap_mi.name = "SculptedWatchCap"
		cap_mi.mesh = st.commit()
		cap_mi.material_override = cmat
		hat_root.add_child(cap_mi)

		_headgear_mesh = hat_root

	_crampon_nodes.clear()
	for foot_candidates in [["foot_l", "LeftFoot", "mixamorig:LeftFoot"], ["foot_r", "RightFoot", "mixamorig:RightFoot"]]:
		var fidx: int = -1
		for fc in foot_candidates:
			fidx = skeleton.find_bone(String(fc))
			if fidx >= 0:
				break
		if fidx < 0:
			continue
		var ba_f := BoneAttachment3D.new()
		ba_f.bone_idx = fidx
		skeleton.add_child(ba_f)
		var plate := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.11, 0.025, 0.24)
		plate.mesh = bm
		plate.position = Vector3(0.0, -0.045, 0.06)
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = Color(0.58, 0.62, 0.68, 1.0)
		pmat.metallic = 0.85
		pmat.roughness = 0.28
		plate.material_override = pmat
		plate.visible = false
		ba_f.add_child(plate)
		_crampon_nodes.append(plate)


func apply_clothing_visuals(equipped_gear: Dictionary, avg_wetness: float = 0.0) -> void:
	var wet_norm: float = clampf(avg_wetness / 100.0, 0.0, 1.0)
	var mesh_map: Dictionary = {
		"outer": "Cloth_jacket",
		"mid": "Cloth_shirt",
		"pants": "Cloth_jeans",
		"boots": "Cloth_boots",
	}
	for slot_name in mesh_map.keys():
		var gid: String = String(equipped_gear.get(slot_name, ""))
		var mname: String = String(mesh_map[slot_name])
		if gid == "" or not _cloth_mats.has(mname):
			continue
		var gs: Dictionary = ItemRegistry.get_gear_spec(gid)
		if gs.is_empty():
			continue
		var base_col: Color = gs.get("tint", Color(0.3, 0.3, 0.3, 1.0))
		var base_rough: float = float(gs.get("roughness", 0.6))
		var wet_col: Color = base_col.darkened(wet_norm * 0.26)
		var wet_rough: float = clampf(base_rough - wet_norm * 0.22, 0.16, 0.95)
		for m in (_cloth_mats[mname] as Array):
			var smat := m as StandardMaterial3D
			if smat != null:
				smat.albedo_color = wet_col
				smat.roughness = wet_rough

	if _headgear_mesh != null and is_instance_valid(_headgear_mesh):
		var hid: String = String(equipped_gear.get("head", ""))
		var has_h: bool = hid != ""
		_headgear_mesh.set_meta("has_hat", has_h)
		_headgear_mesh.visible = has_h and (not _is_first_person)
		if has_h:
			var hgs: Dictionary = ItemRegistry.get_gear_spec(hid)
			if _headgear_mat != null and not hgs.is_empty():
				var hc: Color = hgs.get("tint", Color(0.24, 0.26, 0.22, 1.0))
				_headgear_mat.albedo_color = hc.darkened(wet_norm * 0.22)
				_headgear_mat.roughness = clampf(float(hgs.get("roughness", 0.88)) - wet_norm * 0.18, 0.25, 0.95)
			if hid == "alpine_hood":
				_headgear_mesh.scale = Vector3(1.04, 1.12, 1.06)
			elif hid == "thermal_balaclava":
				_headgear_mesh.scale = Vector3(1.00, 1.05, 1.02)
			else:
				_headgear_mesh.scale = Vector3.ONE

	var show_crampons: bool = String(equipped_gear.get("accessory", "")) == "steel_crampons"
	for cn in _crampon_nodes:
		if is_instance_valid(cn):
			cn.visible = show_crampons

