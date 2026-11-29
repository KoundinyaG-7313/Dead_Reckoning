class_name CharacterRig
extends Node3D

const CHAR_BASE: String = "res://assets/characters/"
const LOOPING_CLIPS: Array[String] = [
	"idle", "idle_breathe", "idle_fidget", "idle_look",
	"walk", "walk_back", "run", "strafe_left", "strafe_right", "fall",
	"crouch_idle", "crouch_walk"
]

var skeleton: Skeleton3D
var anim_player: AnimationPlayer
var chest_lamp_mount: BoneAttachment3D
var _body_root: Node3D
var _rucksack_mesh: Node3D
var _duffel_mesh: Node3D

var _current_clip: String = ""
var _idle_variation_timer: float = 0.0
var _use_look_idle: bool = false
var _crouch_visual: float = 0.0


func _ready() -> void:
	_assemble_character()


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
		inst.free()

	_apply_nocturnal_material_tuning(skeleton)
	_configure_animation_loops()
	_attach_chest_flashlight_socket()
	_attach_bag_mounts()

	play_locomotion(0.0, true, false, false, 0.0, false)


func update_locomotion(
	delta: float,
	horiz_speed: float,
	is_grounded: bool,
	is_sprinting: bool,
	vel_y: float,
	is_crouching: bool = false
) -> void:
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

	# Smooth procedural crouch posture when dedicated crouch clips aren't in the GLB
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

	var body := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.022
	cyl.bottom_radius = 0.026
	cyl.height = 0.13
	body.mesh = cyl
	body.rotation.x = PI * 0.5
	body.position = Vector3(-0.11, 0.09, 0.14)
	body.material_override = ForestMaterials.build_dark_metal_material(Color(0.14, 0.15, 0.16), 0.55, 0.85)
	chest_lamp_mount.add_child(body)

	var lens := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.021
	disc.bottom_radius = 0.021
	disc.height = 0.012
	lens.mesh = disc
	lens.rotation.x = PI * 0.5
	lens.position = Vector3(-0.11, 0.09, 0.21)
	lens.material_override = ForestMaterials.build_emissive_material(Color(1.0, 0.94, 0.82), 5.0)
	chest_lamp_mount.add_child(lens)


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

		_duffel_mesh = Node3D.new()
		_duffel_mesh.position = Vector3(0.02, 0.18, 0.02)
		_duffel_mesh.rotation = Vector3(0.15, 0.0, 0.08)
		hand_attach.add_child(_duffel_mesh)

		var d_mat := StandardMaterial3D.new()
		d_mat.albedo_texture = leather_tex
		d_mat.albedo_color = Color(0.22, 0.25, 0.19, 1.0)
		d_mat.roughness = 0.76
		var d_cyl := MeshInstance3D.new()
		var dcm := CylinderMesh.new(); dcm.top_radius = 0.095; dcm.bottom_radius = 0.095; dcm.height = 0.42; dcm.radial_segments = 12
		d_cyl.mesh = dcm; d_cyl.rotation.x = PI * 0.5
		d_cyl.position = Vector3(0.0, 0.08, 0.0)
		d_cyl.material_override = d_mat
		_duffel_mesh.add_child(d_cyl)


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