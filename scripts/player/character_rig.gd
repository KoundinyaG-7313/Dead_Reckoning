class_name CharacterRig
extends Node3D

const CHAR_BASE: String = "res://assets/characters/"
const LOOPING_CLIPS: Array[String] = [
	"idle", "idle_breathe", "idle_fidget", "idle_look",
	"walk", "walk_back", "run", "strafe_left", "strafe_right", "fall",
	"crouch_idle", "crouch_walk"
]

# Real sourced CC0 3D models already in assets/models/props_hd & props
# rot_3p / rot_fp orient each prop naturally in the palm (3P) and viewmodel (FP)
const HELD_MODEL_SPECS: Dictionary = {
	"flashlight": {"path": "res://assets/models/props_hd/pastic_torch_6v/pastic_torch_6v.gltf", "size": 0.22, "rot_3p": Vector3(0.0, 0.0, 0.0), "rot_fp": Vector3(0.0, PI, 0.0), "off_3p": Vector3(0.0, 0.02, 0.05)},
	"ration": {"path": "res://assets/models/props_hd/russian_food_cans_01/russian_food_cans_01.gltf", "size": 0.14, "rot_3p": Vector3(0.0, 0.4, 0.0), "rot_fp": Vector3(0.15, 0.5, 0.0), "off_3p": Vector3(0.0, 0.02, 0.02)},
	"water": {"path": "res://assets/models/props_hd/plastic_bottle_gallon/plastic_bottle_gallon.gltf", "size": 0.22, "rot_3p": Vector3(0.0, 0.0, 0.0), "rot_fp": Vector3(0.08, 0.2, 0.0), "off_3p": Vector3(0.0, -0.02, 0.03)},
	"canteen": {"path": "res://assets/models/props_hd/plastic_bottle_gallon/plastic_bottle_gallon.gltf", "size": 0.22, "rot_3p": Vector3(0.0, 0.0, 0.0), "rot_fp": Vector3(0.08, 0.2, 0.0), "off_3p": Vector3(0.0, -0.02, 0.03)},
	"medkit": {"path": "res://assets/models/props_hd/medical_box/medical_box.gltf", "size": 0.22, "rot_3p": Vector3(0.0, 1.57, 0.0), "rot_fp": Vector3(0.15, 0.35, 0.0), "off_3p": Vector3(0.0, -0.02, 0.03)},
	"compass": {"path": "res://assets/models/props_hd/seadogs_compass/seadogs_compass.gltf", "size": 0.11, "rot_3p": Vector3(0.25, 0.0, 0.0), "rot_fp": Vector3(0.55, 0.0, 0.0), "off_3p": Vector3(0.0, 0.03, 0.03)},
	"radio": {"path": "res://assets/models/props_hd/vintage_radio_transceiver/vintage_radio_transceiver.gltf", "size": 0.20, "rot_3p": Vector3(0.0, 0.0, 0.0), "rot_fp": Vector3(0.12, -0.25, 0.0), "off_3p": Vector3(0.0, 0.03, 0.03)},
	"knife": {"path": "res://assets/models/props_hd/fish_knife/fish_knife.gltf", "size": 0.24, "rot_3p": Vector3(0.0, 1.57, 0.0), "rot_fp": Vector3(0.25, -1.35, 0.15), "off_3p": Vector3(0.0, 0.02, 0.06)},
	"tools": {"path": "res://assets/models/props_hd/adjustable_wrench/adjustable_wrench.gltf", "size": 0.25, "rot_3p": Vector3(0.0, 0.0, 0.0), "rot_fp": Vector3(0.35, 0.2, 0.1), "off_3p": Vector3(0.0, 0.02, 0.05)},
	"mechanic_tools": {"path": "res://assets/models/props_hd/adjustable_wrench/adjustable_wrench.gltf", "size": 0.25, "rot_3p": Vector3(0.0, 0.0, 0.0), "rot_fp": Vector3(0.35, 0.2, 0.1), "off_3p": Vector3(0.0, 0.02, 0.05)},
	"diesel": {"path": "res://assets/models/props_hd/metal_jerrycan_green/metal_jerrycan_green.gltf", "size": 0.30, "rot_3p": Vector3(0.0, 1.57, 0.0), "rot_fp": Vector3(0.05, 0.4, 0.0), "off_3p": Vector3(0.0, -0.06, 0.02)},
	"battery": {"path": "res://assets/models/props/ammo_box/ammo_box.gltf", "size": 0.14, "rot_3p": Vector3(0.0, 0.0, 0.0), "rot_fp": Vector3(0.15, 0.3, 0.0), "off_3p": Vector3(0.0, 0.02, 0.02)},
	"usgs_map": {"path": "res://assets/models/props_hd/clipboard/clipboard.gltf", "size": 0.24, "rot_3p": Vector3(0.35, 0.0, 0.0), "rot_fp": Vector3(0.50, 0.0, 0.0), "off_3p": Vector3(0.0, 0.03, 0.04)},
	"logbook": {"path": "res://assets/models/props_hd/clipboard/clipboard.gltf", "size": 0.22, "rot_3p": Vector3(0.35, 0.0, 0.0), "rot_fp": Vector3(0.50, 0.0, 0.0), "off_3p": Vector3(0.0, 0.03, 0.04)},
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
var _hand_item_mount: Node3D
var _hair_meshes: Array[MeshInstance3D] = []
var _head_bone_idx: int = -1
var _neck_bone_idx: int = -1
var _upperarm_r_idx: int = -1

var _current_clip: String = ""
var _idle_variation_timer: float = 0.0
var _use_look_idle: bool = false
var _crouch_visual: float = 0.0
var _is_first_person: bool = false
var _held_item_id: String = ""
var _flashlight_on_visual: bool = true
var _chest_torch_lens_mat: StandardMaterial3D = null
var _move_speed_visual: float = 0.0
var _is_sprinting_visual: bool = false
var _loco_phase: float = 0.0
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
			if _upperarm_r_idx >= 0:
				var hide_body_r: bool = (_held_item_id != "") and (_duffel_mesh == null or not _duffel_mesh.visible)
				skeleton.set_bone_pose_scale(_upperarm_r_idx, Vector3(0.001, 0.001, 0.001) if hide_body_r else Vector3.ONE)
		else:
			skeleton.set_bone_pose_scale(_head_bone_idx, Vector3.ONE)
			if _neck_bone_idx >= 0:
				skeleton.set_bone_pose_scale(_neck_bone_idx, Vector3.ONE)
			if _upperarm_r_idx >= 0:
				skeleton.set_bone_pose_scale(_upperarm_r_idx, Vector3.ONE)
	var spd_norm: float = clampf(_move_speed_visual / 4.5, 0.0, 1.25)
	if _move_speed_visual > 0.2:
		_loco_phase += delta * (11.2 if _is_sprinting_visual else (5.2 if _crouch_visual > 0.5 else 7.4)) * maxf(0.65, spd_norm)
	else:
		_loco_phase += delta * 1.4
	if _duffel_mesh != null and _duffel_anchor != null and _duffel_mesh.visible:
		var hand_gp: Vector3 = _duffel_anchor.global_position
		var body_y: float = global_rotation.y
		var amp_p: float = 0.015 if _move_speed_visual <= 0.2 else (0.28 if _is_sprinting_visual else 0.14)
		var amp_r: float = 0.008 if _move_speed_visual <= 0.2 else (0.14 if _is_sprinting_visual else 0.06)
		var sway_p: float = sin(_loco_phase) * amp_p
		var sway_r: float = cos(_loco_phase * 0.5) * amp_r
		var bob_y: float = absf(sin(_loco_phase)) * (0.045 if _is_sprinting_visual else (0.020 if _move_speed_visual > 0.2 else 0.004))
		_duffel_mesh.global_position = hand_gp + Vector3(0.0, -0.02 + bob_y, 0.0)
		_duffel_mesh.global_rotation = Vector3(sway_p, body_y, sway_r)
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
	if chest_lamp_mount != null and is_instance_valid(chest_lamp_mount):
		# Only ONE flashlight exists on the player: show chest-strapped torch ONLY when not held in hand
		chest_lamp_mount.visible = (not _is_first_person) and (_held_item_id != "flashlight")
	if _chest_torch_lens_mat != null:
		_chest_torch_lens_mat.emission_energy_multiplier = 4.2 if _flashlight_on_visual else 0.0
		_chest_torch_lens_mat.albedo_color = Color(1.0, 0.94, 0.82) if _flashlight_on_visual else Color(0.18, 0.19, 0.20)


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
	_attach_chest_flashlight_socket()
	_attach_bag_mounts()
	_attach_gear_visual_sockets()
	_attach_hand_item_socket()

	play_locomotion(0.0, true, false, false, 0.0, false)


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


func set_first_person_mode(enabled: bool) -> void:
	_is_first_person = enabled
	visible = true
	for hm in _hair_meshes:
		if is_instance_valid(hm):
			hm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if enabled else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if _hand_item_mount != null:
		_hand_item_mount.visible = not enabled
	if skeleton != null and _head_bone_idx >= 0:
		skeleton.set_bone_pose_scale(_head_bone_idx, Vector3(0.001, 0.001, 0.001) if enabled else Vector3.ONE)
	if skeleton != null and _neck_bone_idx >= 0:
		skeleton.set_bone_pose_scale(_neck_bone_idx, Vector3(0.62, 0.22, 0.62) if enabled else Vector3.ONE)
	if skeleton != null and _upperarm_r_idx >= 0:
		var hide_body_r: bool = enabled and (_held_item_id != "") and (_duffel_mesh == null or not _duffel_mesh.visible)
		skeleton.set_bone_pose_scale(_upperarm_r_idx, Vector3(0.001, 0.001, 0.001) if hide_body_r else Vector3.ONE)
	if _headgear_mesh != null and is_instance_valid(_headgear_mesh):
		_headgear_mesh.visible = (not enabled) and bool(_headgear_mesh.get_meta("has_hat", false))


func clear_held_item() -> void:
	_held_item_id = ""
	if _hand_item_mount == null:
		return
	for ch in _hand_item_mount.get_children():
		_hand_item_mount.remove_child(ch)
		ch.queue_free()
	_hand_item_mount.position = Vector3(-0.025, 0.095, 0.035)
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
		_hand_item_mount.add_child(prop)
		_hand_item_mount.visible = not _is_first_person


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

	# Wrap in a pivot so hierarchical glTF child transforms are centered accurately in the palm
	var pivot := Node3D.new()
	pivot.name = "Pivot"
	pivot.add_child(inst)
	holder.add_child(pivot)

	_normalize_prop_hierarchy(inst, pivot, float(spec.get("size", 0.22)))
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
	_hand_item_mount.position = Vector3(-0.025, 0.095, 0.035)
	attach.add_child(_hand_item_mount)


func set_flashlight_visual_state(is_on: bool) -> void:
	_flashlight_on_visual = is_on


func update_locomotion(
	delta: float,
	horiz_speed: float,
	is_grounded: bool,
	is_sprinting: bool,
	vel_y: float,
	is_crouching: bool = false
) -> void:
	_move_speed_visual = horiz_speed
	_is_sprinting_visual = is_sprinting
	if anim_player == null:
		return

	if horiz_speed < 0.2 and is_grounded:
		_idle_variation_timer += delta
		if _idle_variation_timer > 6.5:
			_idle_variation_timer = 0.0
			_use_look_idle = not _use_look_idle
	else:
		_idle_variation_timer = 0.0
		_use_look_idle = false

	_crouch_visual = lerpf(_crouch_visual, 1.0 if (is_crouching and is_grounded) else 0.0, minf(1.0, 12.0 * delta))
	if _body_root != null:
		var has_native_crouch: bool = anim_player.has_animation("crouch_walk") or anim_player.has_animation("crouch_idle")
		if not has_native_crouch:
			_body_root.scale = Vector3(1.0, lerpf(1.0, 0.74, _crouch_visual), 1.0)
			_body_root.rotation.x = lerpf(0.0, 0.14, _crouch_visual)
		else:
			_body_root.scale = Vector3.ONE
			_body_root.rotation.x = 0.0

	play_locomotion(horiz_speed, is_grounded, is_sprinting, _use_look_idle, vel_y, is_crouching)


func play_locomotion(
	horiz_speed: float,
	is_grounded: bool,
	is_sprinting: bool,
	look_around: bool,
	vel_y: float,
	is_crouching: bool = false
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
			speed_scale = clampf(horiz_speed / 1.45, 0.55, 0.95)
			blend = 0.22
		else:
			target = "crouch_idle" if anim_player.has_animation("crouch_idle") else "idle"
			blend = 0.28
	elif horiz_speed > 3.25 or (is_sprinting and horiz_speed > 1.8):
		target = "run"
		speed_scale = clampf(horiz_speed / 3.65, 0.85, 1.45)
		blend = 0.18
	elif horiz_speed > 0.22:
		target = "walk"
		speed_scale = clampf(horiz_speed / 1.55, 0.72, 1.45)
		blend = 0.20
	else:
		target = "idle_look" if look_around and anim_player.has_animation("idle_look") else "idle"
		blend = 0.35

	if not anim_player.has_animation(target):
		target = "idle"

	if _current_clip != target:
		anim_player.play(target, blend, speed_scale)
		_current_clip = target
	else:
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


func _attach_chest_flashlight_socket() -> void:
	if skeleton == null:
		return
	var bone_idx: int = skeleton.find_bone("spine_03")
	if bone_idx < 0:
		return

	chest_lamp_mount = BoneAttachment3D.new()
	chest_lamp_mount.name = "ChestLampSocket"
	chest_lamp_mount.bone_name = "spine_03"
	skeleton.add_child(chest_lamp_mount)

	# Single-flashlight rule: mount the SAME 6V torch model clipped to the chest strap ONLY when
	# another item occupies the player's hand (_held_item_id != "flashlight").
	# Override the model's REAL glass lens surface directly so there is no floating disc offset.
	_chest_torch_lens_mat = ForestMaterials.build_emissive_material(Color(1.0, 0.94, 0.82), 4.2).duplicate() as StandardMaterial3D
	var stowed_torch: Node3D = build_held_item_mesh("flashlight", false)
	if stowed_torch != null:
		stowed_torch.position = Vector3(-0.08, 0.08, 0.16)
		stowed_torch.scale = Vector3.ONE * 0.72
		chest_lamp_mount.add_child(stowed_torch)
		for mi in _collect_meshes(stowed_torch):
			if mi.mesh == null:
				continue
			for s in range(mi.mesh.get_surface_count()):
				var sm := mi.get_active_material(s)
				if sm != null and sm.resource_name.to_lower().contains("glass"):
					mi.set_surface_override_material(s, _chest_torch_lens_mat)
	chest_lamp_mount.visible = false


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

		_rucksack_mesh = Node3D.new()
		_rucksack_mesh.position = Vector3(0.0, 0.02, -0.105)
		_rucksack_mesh.rotation = Vector3(0.06, 0.0, 0.0)
		spine_attach.add_child(_rucksack_mesh)

		var main_body := MeshInstance3D.new()
		var cm := CapsuleMesh.new(); cm.radius = 0.105; cm.height = 0.34; cm.radial_segments = 12
		main_body.mesh = cm; main_body.scale = Vector3(1.10, 1.0, 0.56); main_body.material_override = pack_mat
		_rucksack_mesh.add_child(main_body)

		for sx_p in [-0.115, 0.115]:
			var pocket := MeshInstance3D.new()
			var pm := CapsuleMesh.new(); pm.radius = 0.036; pm.height = 0.20; pm.radial_segments = 10
			pocket.mesh = pm; pocket.position = Vector3(sx_p, -0.02, -0.005); pocket.scale = Vector3(0.75, 1.0, 0.85)
			pocket.material_override = pack_mat
			_rucksack_mesh.add_child(pocket)

		var top_flap := MeshInstance3D.new()
		var fm := SphereMesh.new(); fm.radius = 0.115; fm.height = 0.14; fm.radial_segments = 12
		top_flap.mesh = fm; top_flap.position = Vector3(0.0, 0.135, -0.005); top_flap.scale = Vector3(1.02, 0.65, 0.58)
		top_flap.material_override = bedroll_mat
		_rucksack_mesh.add_child(top_flap)

		var bedroll := MeshInstance3D.new()
		var rm := CylinderMesh.new(); rm.top_radius = 0.048; rm.bottom_radius = 0.048; rm.height = 0.28; rm.radial_segments = 10
		bedroll.mesh = rm; bedroll.rotation.z = PI * 0.5
		bedroll.position = Vector3(0.0, 0.20, -0.01)
		bedroll.material_override = bedroll_mat
		_rucksack_mesh.add_child(bedroll)

		for bx in [-0.065, 0.065]:
			var strap := MeshInstance3D.new()
			var sm := BoxMesh.new(); sm.size = Vector3(0.022, 0.24, 0.012)
			strap.mesh = sm; strap.position = Vector3(bx, 0.06, -0.064)
			strap.material_override = strap_mat
			_rucksack_mesh.add_child(strap)

	if skeleton.find_bone("hand_r") >= 0:
		var hand_attach := BoneAttachment3D.new()
		hand_attach.name = "DuffelMount"
		hand_attach.bone_name = "hand_r"
		skeleton.add_child(hand_attach)

		_duffel_anchor = Node3D.new()
		_duffel_anchor.name = "DuffelAnchor"
		_duffel_anchor.position = Vector3(0.02, 0.02, 0.0)
		hand_attach.add_child(_duffel_anchor)

		# Detailed strapped canvas holdall hanging upright beneath right palm (world-aligned in _process)
		_duffel_mesh = Node3D.new()
		_duffel_mesh.name = "HeldDuffelBag"
		_duffel_mesh.top_level = true
		add_child(_duffel_mesh)

		var d_mat := StandardMaterial3D.new()
		d_mat.albedo_texture = leather_tex
		d_mat.albedo_color = Color(0.24, 0.27, 0.20, 1.0)
		d_mat.roughness = 0.84
		var d_trim := StandardMaterial3D.new()
		d_trim.albedo_color = Color(0.11, 0.09, 0.08, 1.0)
		d_trim.roughness = 0.72

		var d_body := MeshInstance3D.new()
		var dcm := CapsuleMesh.new(); dcm.radius = 0.088; dcm.height = 0.44; dcm.radial_segments = 14
		d_body.mesh = dcm
		d_body.rotation.x = PI * 0.5
		d_body.position = Vector3(0.05, -0.17, 0.0)
		d_body.scale = Vector3(0.92, 1.0, 0.96)
		d_body.material_override = d_mat
		_duffel_mesh.add_child(d_body)

		for sz in [-0.11, 0.11]:
			var cinch := MeshInstance3D.new()
			var c_mesh := CylinderMesh.new(); c_mesh.top_radius = 0.091; c_mesh.bottom_radius = 0.091; c_mesh.height = 0.026; c_mesh.radial_segments = 14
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
	if _rucksack_mesh != null:
		_rucksack_mesh.visible = has_ruck
	if _duffel_mesh != null:
		_duffel_mesh.visible = has_duffel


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
		# Snug fitted 1998 wool watch-cap/beanie + folded cuff aligned strictly to Hair_short04 skull bounds
		var hat_root := Node3D.new()
		hat_root.name = "WatchCapRoot"
		hat_root.position = Vector3(0.0, 0.080, 0.002)
		hat_root.rotation = Vector3(0.04, 0.0, 0.0)
		hat_root.set_meta("has_hat", true)
		hat_root.visible = not _is_first_person
		ba_h.add_child(hat_root)

		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = Color(0.22, 0.24, 0.20, 1.0)
		cmat.roughness = 0.90
		_headgear_mat = cmat

		var crown := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.098
		sm.height = 0.136
		sm.radial_segments = 16
		sm.rings = 10
		crown.mesh = sm
		crown.position = Vector3(0.0, 0.022, 0.0)
		crown.scale = Vector3(0.93, 1.00, 1.08)
		crown.material_override = cmat
		hat_root.add_child(crown)

		var cuff := MeshInstance3D.new()
		var cm_b := CylinderMesh.new()
		cm_b.top_radius = 0.098
		cm_b.bottom_radius = 0.100
		cm_b.height = 0.048
		cm_b.radial_segments = 16
		cuff.mesh = cm_b
		cuff.position = Vector3(0.0, -0.008, 0.004)
		cuff.scale = Vector3(0.95, 1.00, 1.11)
		cuff.material_override = cmat
		hat_root.add_child(cuff)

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

