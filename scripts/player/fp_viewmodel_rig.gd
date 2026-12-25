class_name FPViewmodelRig
extends Node3D

## First-person forearms, articulated hands & jacket sleeves extracted directly
## from the player's MakeHuman CharacterCreator rig (`base_body_anim.glb` + `clothing_jacket.glb`).
## Uses un-mirrored bone extraction for both right (dominant) and left (support) arms so normals
## and skinning stay true, shares skin/normal and jacket textures, syncs equipped gear/wetness,
## and poses both hands onto held items (two-handed rifle forend cradle & pistol support cup).

const CHAR_BASE: String = "res://assets/characters/"
const ARM_WEIGHT_THRESHOLD: float = 0.42

const RIGHT_ARM_BONES: Array[String] = [
	"lowerarm_r", "hand_r",
	"index_01_r", "index_02_r", "index_03_r",
	"middle_01_r", "middle_02_r", "middle_03_r",
	"ring_01_r", "ring_02_r", "ring_03_r",
	"pinky_01_r", "pinky_02_r", "pinky_03_r",
	"thumb_01_r", "thumb_02_r", "thumb_03_r",
]

const SLEEVE_BONES: Array[String] = [
	"upperarm_r", "lowerarm_r", "hand_r",
]

const LEFT_ARM_BONES: Array[String] = [
	"lowerarm_l", "hand_l",
	"index_01_l", "index_02_l", "index_03_l",
	"middle_01_l", "middle_02_l", "middle_03_l",
	"ring_01_l", "ring_02_l", "ring_03_l",
	"pinky_01_l", "pinky_02_l", "pinky_03_l",
	"thumb_01_l", "thumb_02_l", "thumb_03_l",
]

const LEFT_SLEEVE_BONES: Array[String] = [
	"upperarm_l", "lowerarm_l", "hand_l",
]

# Static caches so repeated item switches cost < 0.1 ms
static var _arm_mesh_cache: ArrayMesh = null
static var _sleeve_mesh_cache: ArrayMesh = null
static var _left_arm_mesh_cache: ArrayMesh = null
static var _left_sleeve_mesh_cache: ArrayMesh = null
static var _cache_built: bool = false

var _skel: Skeleton3D = null
var _left_skel: Skeleton3D = null
var _body_pivot: Node3D = null
var _left_pivot: Node3D = null
var _arm_mi: MeshInstance3D = null
var _sleeve_mi: MeshInstance3D = null
var _left_arm_mi: MeshInstance3D = null
var _left_sleeve_mi: MeshInstance3D = null
var _skin_mat: StandardMaterial3D = null
var _sleeve_mat: StandardMaterial3D = null
var _torch_lens_mat: StandardMaterial3D = null
var _flashlight_on_visual: bool = true
var _base_skin_albedo: Color = Color(0.92, 0.78, 0.68, 1.0)
var _base_skin_tex: Texture2D = null
var _base_skin_norm: Texture2D = null
var _current_grip: String = "handle"
var _bone_rest_rots: Dictionary = {}
var _breath_phase: float = 0.0
var _recoil: float = 0.0


func _ready() -> void:
	_build_viewmodel()


func _build_viewmodel() -> void:
	var bps: PackedScene = ResourceLoader.load(CHAR_BASE + "base_body_anim.glb") as PackedScene
	if bps == null:
		return
	var binst: Node3D = bps.instantiate() as Node3D
	var src_skel: Skeleton3D = _find_node_by_class(binst, "Skeleton3D") as Skeleton3D
	if src_skel == null:
		binst.free()
		return

	# Ensure filtered right-arm skin & right-sleeve jacket ArrayMeshes are extracted once
	if not _cache_built:
		_build_static_caches(binst, src_skel)

	# Re-parent only the clean Skeleton3D (strip cameras/meshes/animationplayer)
	src_skel.owner = null
	src_skel.get_parent().remove_child(src_skel)
	for ch in src_skel.get_children():
		src_skel.remove_child(ch)
		ch.free()
	binst.free()

	_skel = src_skel
	_skel.name = "FPSkeleton"
	for i in range(_skel.get_bone_count()):
		_bone_rest_rots[_skel.get_bone_name(i)] = _skel.get_bone_rest(i).basis.get_rotation_quaternion()

	# Clean un-mirrored duplicate skeleton for the left support arm (never negatively scaled!)
	_left_skel = _skel.duplicate() as Skeleton3D
	_left_skel.name = "FPLeftSkeleton"

	# Align the extracted right hand/forearm cleanly into _fp_item_anchor space
	_body_pivot = Node3D.new()
	_body_pivot.name = "FPArmPivot"
	add_child(_body_pivot)
	_body_pivot.add_child(_skel)

	# Keep the left support arm under _body_pivot so recoil & breathing move both hands together
	_left_pivot = Node3D.new()
	_left_pivot.name = "FPLeftArmPivot"
	_left_pivot.visible = false
	_body_pivot.add_child(_left_pivot)
	_left_pivot.add_child(_left_skel)

	_align_arm_to_grip_space()

	# Create real textured skin & jacket sleeve materials sharing the exact character maps
	_skin_mat = StandardMaterial3D.new()
	_base_skin_tex = ResourceLoader.load(CHAR_BASE + "base_body_anim_skin_albedo.jpg") as Texture2D
	_base_skin_norm = ResourceLoader.load(CHAR_BASE + "base_body_anim_skin_normal.jpg") as Texture2D
	_skin_mat.albedo_texture = _base_skin_tex
	_skin_mat.albedo_color = _base_skin_albedo
	if _base_skin_norm != null:
		_skin_mat.normal_enabled = true
		_skin_mat.normal_texture = _base_skin_norm
		_skin_mat.normal_scale = 0.85
	_skin_mat.roughness = 0.58
	_skin_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_skin_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	_sleeve_mat = StandardMaterial3D.new()
	_sleeve_mat.albedo_texture = ResourceLoader.load(CHAR_BASE + "clothing_jacket_cloth_jacket_albedo.jpg") as Texture2D
	var j_norm: Texture2D = ResourceLoader.load(CHAR_BASE + "clothing_jacket_cloth_jacket_normal.jpg") as Texture2D
	if j_norm != null:
		_sleeve_mat.normal_enabled = true
		_sleeve_mat.normal_texture = j_norm
		_sleeve_mat.normal_scale = 1.05
	_sleeve_mat.albedo_color = Color(0.18, 0.23, 0.18, 1.0)
	_sleeve_mat.roughness = 0.92
	_sleeve_mat.metallic_specular = 0.10
	_sleeve_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_sleeve_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	if _arm_mesh_cache != null:
		_arm_mi = MeshInstance3D.new()
		_arm_mi.name = "FPHandAndForearm"
		_arm_mi.mesh = _arm_mesh_cache
		_arm_mi.material_override = _skin_mat
		_arm_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_arm_mi.extra_cull_margin = 1.0
		_skel.add_child(_arm_mi)
		_arm_mi.skeleton = NodePath("..")

	if _sleeve_mesh_cache != null:
		_sleeve_mi = MeshInstance3D.new()
		_sleeve_mi.name = "FPJacketSleeve"
		_sleeve_mi.mesh = _sleeve_mesh_cache
		_sleeve_mi.material_override = _sleeve_mat
		_sleeve_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_sleeve_mi.extra_cull_margin = 1.0
		_skel.add_child(_sleeve_mi)
		_sleeve_mi.skeleton = NodePath("..")

	if _left_arm_mesh_cache != null and _left_skel != null:
		_left_arm_mi = MeshInstance3D.new()
		_left_arm_mi.name = "FPLeftHandAndForearm"
		_left_arm_mi.mesh = _left_arm_mesh_cache
		_left_arm_mi.material_override = _skin_mat
		_left_arm_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_left_arm_mi.extra_cull_margin = 1.0
		_left_skel.add_child(_left_arm_mi)
		_left_arm_mi.skeleton = NodePath("..")

	if _left_sleeve_mesh_cache != null and _left_skel != null:
		_left_sleeve_mi = MeshInstance3D.new()
		_left_sleeve_mi.name = "FPLeftJacketSleeve"
		_left_sleeve_mi.mesh = _left_sleeve_mesh_cache
		_left_sleeve_mi.material_override = _sleeve_mat
		_left_sleeve_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_left_sleeve_mi.extra_cull_margin = 1.0
		_left_skel.add_child(_left_sleeve_mi)
		_left_sleeve_mi.skeleton = NodePath("..")

	set_grip_for_item("flashlight")


func _align_arm_to_grip_space() -> void:
	if _skel == null:
		return
	var i_elbow: int = _skel.find_bone("lowerarm_r")
	var i_hand: int = _skel.find_bone("hand_r")
	var i_mid: int = _skel.find_bone("middle_01_r")
	var i_thumb: int = _skel.find_bone("thumb_01_r")
	var i_pinky: int = _skel.find_bone("pinky_01_r")
	if i_elbow < 0 or i_hand < 0 or i_mid < 0 or i_thumb < 0 or i_pinky < 0:
		return

	var p_elbow: Vector3 = _skel.get_bone_global_rest(i_elbow).origin
	var p_hand: Vector3 = _skel.get_bone_global_rest(i_hand).origin
	var p_mid: Vector3 = _skel.get_bone_global_rest(i_mid).origin
	var p_thumb: Vector3 = _skel.get_bone_global_rest(i_thumb).origin
	var p_pinky: Vector3 = _skel.get_bone_global_rest(i_pinky).origin

	# Source orthonormal frame of the right hand (palm center pointing down fingers, thumb = up)
	var src_fwd: Vector3 = (p_mid - p_elbow).normalized()
	var src_up_raw: Vector3 = (p_thumb - p_pinky).normalized()
	var src_right: Vector3 = src_fwd.cross(src_up_raw).normalized()
	var src_up: Vector3 = src_right.cross(src_fwd).normalized()
	var src_basis := Basis(src_right, src_up, -src_fwd)

	# Target frame in _fp_item_anchor space: forearm enters cleanly from bottom-right
	# toward the held prop at (0, 0, 0), thumb resting along upper side of the grip
	var tgt_fwd: Vector3 = Vector3(-0.28, 0.36, -0.89).normalized()
	var tgt_up_raw: Vector3 = Vector3(-0.18, 0.94, 0.28).normalized()
	var tgt_right: Vector3 = tgt_fwd.cross(tgt_up_raw).normalized()
	var tgt_up: Vector3 = tgt_right.cross(tgt_fwd).normalized()
	var tgt_basis := Basis(tgt_right, tgt_up, -tgt_fwd)

	var rot_basis: Basis = tgt_basis * src_basis.inverse()
	_skel.transform = Transform3D(rot_basis, Vector3.ZERO)
	# Shift palm midpoint directly onto the item grip pocket
	var palm_local: Vector3 = p_hand.lerp(p_mid, 0.55)
	_skel.position = Vector3(0.032, -0.056, 0.068) - (rot_basis * palm_local)


func set_grip_for_item(item_id: String) -> void:
	if item_id in ["compass", "radio", "ration", "usgs_map", "logbook"]:
		_current_grip = "cradle"
	elif item_id in ["water", "canteen", "medkit", "battery"]:
		_current_grip = "hold_box"
	elif item_id == "pistol":
		_current_grip = "pistol"
	elif item_id == "rifle":
		_current_grip = "rifle"
	elif item_id == "flashlight":
		_current_grip = "overhand_lantern"
	elif item_id == "":
		_current_grip = "open"
	else:
		_current_grip = "handle"
	_apply_grip_pose(_current_grip)

	# Fine-tune palm contact offset per held prop silhouette
	if _skel == null:
		return
	var i_hand: int = _skel.find_bone("hand_r")
	var i_mid: int = _skel.find_bone("middle_01_r")
	if i_hand < 0 or i_mid < 0:
		return
	var palm_local: Vector3 = _skel.get_bone_global_rest(i_hand).origin.lerp(_skel.get_bone_global_rest(i_mid).origin, 0.55)
	var offset: Vector3 = Vector3(0.026, -0.036, 0.048)
	# Switch arm angle between upright handle grip, flat palm-up cradle, and straight bore-aligned weapon hold!
	if _current_grip == "cradle":
		_align_arm_cradle_space()
	elif _current_grip == "overhand_lantern":
		_align_arm_overhand_lantern()
	elif _current_grip == "pistol":
		_align_arm_weapon_space(false)
	elif _current_grip == "rifle":
		_align_arm_weapon_space(true)
	else:
		_align_arm_to_grip_space()
	match item_id:
		"flashlight": offset = Vector3(0.022, 0.058, 0.018)
		"pistol": offset = Vector3(0.018, -0.032, 0.056)
		"rifle": offset = Vector3(0.014, -0.044, 0.258)
		"knife": offset = Vector3(0.018, -0.036, 0.042)
		"compass": offset = Vector3(0.016, -0.056, 0.026)
		"radio": offset = Vector3(0.018, -0.088, 0.042)
		"usgs_map", "logbook": offset = Vector3(0.016, -0.056, 0.044)
		"water", "canteen": offset = Vector3(0.070, 0.026, 0.032)
		"ration": offset = Vector3(0.020, -0.068, 0.034)
		"medkit": offset = Vector3(0.032, -0.042, 0.042)
		"diesel": offset = Vector3(0.020, 0.020, 0.044)
		"battery": offset = Vector3(0.020, -0.032, 0.034)
		"tools", "mechanic_tools": offset = Vector3(0.018, -0.030, 0.040)
	_skel.position = offset - (_skel.transform.basis * palm_local)
	_ensure_left_support_hand(item_id)


func _align_arm_overhand_lantern() -> void:
	if _skel == null:
		return
	var i_elbow: int = _skel.find_bone("lowerarm_r")
	var i_mid: int = _skel.find_bone("middle_01_r")
	var i_thumb: int = _skel.find_bone("thumb_01_r")
	var i_pinky: int = _skel.find_bone("pinky_01_r")
	if i_elbow < 0 or i_mid < 0 or i_thumb < 0 or i_pinky < 0:
		return
	var p_elbow: Vector3 = _skel.get_bone_global_rest(i_elbow).origin
	var p_mid: Vector3 = _skel.get_bone_global_rest(i_mid).origin
	var p_thumb: Vector3 = _skel.get_bone_global_rest(i_thumb).origin
	var p_pinky: Vector3 = _skel.get_bone_global_rest(i_pinky).origin
	var src_fwd: Vector3 = (p_mid - p_elbow).normalized()
	var src_up_raw: Vector3 = (p_thumb - p_pinky).normalized()
	var src_right: Vector3 = src_fwd.cross(src_up_raw).normalized()
	var src_up: Vector3 = src_right.cross(src_fwd).normalized()
	var src_basis := Basis(src_right, src_up, -src_fwd)
	# Suitcase/overhand carry: palm faces DOWN over the top bail handle, wrist level at waist height!
	var tgt_fwd: Vector3 = Vector3(-0.34, -0.06, -0.94).normalized()
	var tgt_up_raw: Vector3 = Vector3(-0.92, -0.18, 0.34).normalized()
	var tgt_right: Vector3 = tgt_fwd.cross(tgt_up_raw).normalized()
	var tgt_up: Vector3 = tgt_right.cross(tgt_fwd).normalized()
	var tgt_basis := Basis(tgt_right, tgt_up, -tgt_fwd)
	_skel.transform = Transform3D(tgt_basis * src_basis.inverse(), Vector3.ZERO)


func _align_arm_weapon_space(for_rifle: bool) -> void:
	if _skel == null:
		return
	var i_elbow: int = _skel.find_bone("lowerarm_r")
	var i_mid: int = _skel.find_bone("middle_01_r")
	var i_thumb: int = _skel.find_bone("thumb_01_r")
	var i_pinky: int = _skel.find_bone("pinky_01_r")
	if i_elbow < 0 or i_mid < 0 or i_thumb < 0 or i_pinky < 0:
		return
	var p_elbow: Vector3 = _skel.get_bone_global_rest(i_elbow).origin
	var p_mid: Vector3 = _skel.get_bone_global_rest(i_mid).origin
	var p_thumb: Vector3 = _skel.get_bone_global_rest(i_thumb).origin
	var p_pinky: Vector3 = _skel.get_bone_global_rest(i_pinky).origin
	var src_fwd: Vector3 = (p_mid - p_elbow).normalized()
	var src_up_raw: Vector3 = (p_thumb - p_pinky).normalized()
	var src_right: Vector3 = src_fwd.cross(src_up_raw).normalized()
	var src_up: Vector3 = src_right.cross(src_fwd).normalized()
	var src_basis := Basis(src_right, src_up, -src_fwd)
	# Straight natural shooting stance: forearm aligned nearly collinear with the barrel (-Z), thumb side UP (+Y)!
	var tgt_fwd: Vector3 = Vector3(-0.20, 0.08, -0.97).normalized() if for_rifle else Vector3(-0.08, 0.06, -0.995).normalized()
	var tgt_up_raw: Vector3 = Vector3(0.0, 0.99, 0.14).normalized()
	var tgt_right: Vector3 = tgt_fwd.cross(tgt_up_raw).normalized()
	var tgt_up: Vector3 = tgt_right.cross(tgt_fwd).normalized()
	var tgt_basis := Basis(tgt_right, tgt_up, -tgt_fwd)
	_skel.transform = Transform3D(tgt_basis * src_basis.inverse(), Vector3.ZERO)


func _ensure_left_support_hand(item_id: String) -> void:
	if _left_pivot == null or _left_skel == null:
		return
	if item_id != "rifle" and item_id != "pistol":
		_left_pivot.visible = false
		return

	_left_pivot.visible = true
	var i_elbow: int = _left_skel.find_bone("lowerarm_l")
	var i_hand: int = _left_skel.find_bone("hand_l")
	var i_mid: int = _left_skel.find_bone("middle_01_l")
	var i_thumb: int = _left_skel.find_bone("thumb_01_l")
	var i_pinky: int = _left_skel.find_bone("pinky_01_l")
	if i_elbow < 0 or i_hand < 0 or i_mid < 0 or i_thumb < 0 or i_pinky < 0:
		_left_pivot.visible = false
		return

	var p_elbow: Vector3 = _left_skel.get_bone_global_rest(i_elbow).origin
	var p_hand: Vector3 = _left_skel.get_bone_global_rest(i_hand).origin
	var p_mid: Vector3 = _left_skel.get_bone_global_rest(i_mid).origin
	var p_thumb: Vector3 = _left_skel.get_bone_global_rest(i_thumb).origin
	var p_pinky: Vector3 = _left_skel.get_bone_global_rest(i_pinky).origin

	# Right-handed source frame on LEFT arm: X = palm normal, Y = thumb edge, -Z = forearm->fingers
	var src_fwd: Vector3 = (p_mid - p_elbow).normalized()
	var src_thumb_raw: Vector3 = (p_thumb - p_pinky).normalized()
	var src_palm: Vector3 = src_fwd.cross(src_thumb_raw).normalized()
	var src_thumb: Vector3 = src_palm.cross(src_fwd).normalized()
	var src_basis := Basis(src_palm, src_thumb, -src_fwd)

	var palm_local: Vector3 = p_hand.lerp(p_mid, 0.55)
	if item_id == "rifle":
		# Cradle the wooden forend from underneath: forearm sweeps cleanly off bottom-left edge!
		var tgt_fwd: Vector3 = Vector3(0.42, 0.30, -0.85).normalized()
		var tgt_palm_raw: Vector3 = Vector3(0.36, 0.90, 0.24).normalized()
		var tgt_palm: Vector3 = (tgt_palm_raw - tgt_fwd * tgt_palm_raw.dot(tgt_fwd)).normalized()
		var tgt_thumb: Vector3 = tgt_palm.cross(tgt_fwd).normalized()
		var tgt_basis := Basis(tgt_palm, tgt_thumb, -tgt_fwd)
		_left_skel.transform = Transform3D(tgt_basis * src_basis.inverse(), Vector3.ZERO)
		var forend_anchor := Vector3(0.002, -0.052, -0.175)
		_left_skel.position = forend_anchor - (_left_skel.transform.basis * palm_local)
		_apply_left_support_pose(true)
	else:
		# Two-handed pistol support cup hugging the left side & front of the right grip hand
		var tgt_fwd: Vector3 = Vector3(0.42, 0.22, -0.88).normalized()
		var tgt_palm_raw: Vector3 = Vector3(0.72, 0.62, 0.30).normalized()
		var tgt_palm: Vector3 = (tgt_palm_raw - tgt_fwd * tgt_palm_raw.dot(tgt_fwd)).normalized()
		var tgt_thumb: Vector3 = tgt_palm.cross(tgt_fwd).normalized()
		var tgt_basis := Basis(tgt_palm, tgt_thumb, -tgt_fwd)
		_left_skel.transform = Transform3D(tgt_basis * src_basis.inverse(), Vector3.ZERO)
		var cup_anchor := Vector3(-0.008, -0.062, 0.048)
		_left_skel.position = cup_anchor - (_left_skel.transform.basis * palm_local)
		_apply_left_support_pose(false)


func _apply_left_support_pose(for_rifle: bool) -> void:
	if _left_skel == null:
		return
	if for_rifle:
		# Gentle upward cradle around the wooden forend with thumb forward along the left rail
		for finger in ["index", "middle", "ring", "pinky"]:
			_rot_bone_add_on(_left_skel, finger + "_01_l", Vector3(0.82, 0.0, 0.0))
			_rot_bone_add_on(_left_skel, finger + "_02_l", Vector3(0.98, 0.0, 0.0))
			_rot_bone_add_on(_left_skel, finger + "_03_l", Vector3(0.62, 0.0, 0.0))
		_rot_bone_add_on(_left_skel, "thumb_01_l", Vector3(0.32, 0.0, 0.26))
		_rot_bone_add_on(_left_skel, "thumb_02_l", Vector3(0.34, 0.0, 0.12))
		_rot_bone_add_on(_left_skel, "thumb_03_l", Vector3(0.18, 0.0, 0.0))
		_rot_bone_add_on(_left_skel, "hand_l", Vector3(-0.10, 0.0, -0.06))
	else:
		# Wrapped support fingers & forward-aligned thumb along the left dust cover
		for finger in ["index", "middle", "ring", "pinky"]:
			_rot_bone_add_on(_left_skel, finger + "_01_l", Vector3(0.96, 0.0, 0.0))
			_rot_bone_add_on(_left_skel, finger + "_02_l", Vector3(1.08, 0.0, 0.0))
			_rot_bone_add_on(_left_skel, finger + "_03_l", Vector3(0.66, 0.0, 0.0))
		_rot_bone_add_on(_left_skel, "thumb_01_l", Vector3(0.24, 0.0, 0.34))
		_rot_bone_add_on(_left_skel, "thumb_02_l", Vector3(0.18, 0.0, 0.12))
		_rot_bone_add_on(_left_skel, "thumb_03_l", Vector3(0.08, 0.0, 0.0))
		_rot_bone_add_on(_left_skel, "hand_l", Vector3(-0.08, 0.0, 0.0))


func _align_arm_cradle_space() -> void:
	if _skel == null:
		return
	var i_elbow: int = _skel.find_bone("lowerarm_r")
	var i_hand: int = _skel.find_bone("hand_r")
	var i_mid: int = _skel.find_bone("middle_01_r")
	var i_thumb: int = _skel.find_bone("thumb_01_r")
	var i_pinky: int = _skel.find_bone("pinky_01_r")
	if i_elbow < 0 or i_hand < 0 or i_mid < 0 or i_thumb < 0 or i_pinky < 0:
		return
	var p_elbow: Vector3 = _skel.get_bone_global_rest(i_elbow).origin
	var p_mid: Vector3 = _skel.get_bone_global_rest(i_mid).origin
	var p_thumb: Vector3 = _skel.get_bone_global_rest(i_thumb).origin
	var p_pinky: Vector3 = _skel.get_bone_global_rest(i_pinky).origin
	var src_fwd: Vector3 = (p_mid - p_elbow).normalized()
	var src_up_raw: Vector3 = (p_thumb - p_pinky).normalized()
	var src_right: Vector3 = src_fwd.cross(src_up_raw).normalized()
	var src_up: Vector3 = src_right.cross(src_fwd).normalized()
	var src_basis := Basis(src_right, src_up, -src_fwd)
	# Roll palm flat UPWARD (+Y palm normal facing the sky, fingers curling gently upward!)
	var tgt_fwd: Vector3 = Vector3(-0.26, 0.14, -0.95).normalized()
	var tgt_up_raw: Vector3 = Vector3(0.94, 0.24, -0.22).normalized()
	var tgt_right: Vector3 = tgt_fwd.cross(tgt_up_raw).normalized()
	var tgt_up: Vector3 = tgt_right.cross(tgt_fwd).normalized()
	var tgt_basis := Basis(tgt_right, tgt_up, -tgt_fwd)
	_skel.transform = Transform3D(tgt_basis * src_basis.inverse(), Vector3.ZERO)


func set_flashlight_visual_state(is_on: bool) -> void:
	_flashlight_on_visual = is_on
	if _torch_lens_mat != null:
		_torch_lens_mat.emission_energy_multiplier = 4.2 if is_on else 0.0
		_torch_lens_mat.albedo_color = Color(1.0, 0.94, 0.82) if is_on else Color(0.16, 0.17, 0.18)


func bind_fp_prop_torch_lens(prop_node: Node) -> void:
	if _torch_lens_mat == null:
		_torch_lens_mat = ForestMaterials.build_emissive_material(Color(1.0, 0.94, 0.82), 4.2).duplicate() as StandardMaterial3D
	CharacterRig.apply_torch_lens_material(prop_node, _torch_lens_mat)
	set_flashlight_visual_state(_flashlight_on_visual)


func trigger_use_pulse() -> void:
	_recoil = 1.0


func update_state(delta: float, is_moving: bool, is_sprinting: bool) -> void:
	_breath_phase += delta * (6.0 if is_sprinting else (3.4 if is_moving else 1.5))
	_recoil = lerpf(_recoil, 0.0, minf(1.0, delta * 10.0))
	if _body_pivot != null:
		var breath_x: float = sin(_breath_phase * 0.5) * 0.004
		var breath_y: float = cos(_breath_phase) * 0.003
		_body_pivot.position = Vector3(breath_x, breath_y, _recoil * 0.015)
		_body_pivot.rotation = Vector3(-_recoil * 0.08, 0.0, 0.0)


func apply_clothing_state(equipped_gear: Dictionary, avg_wetness: float) -> void:
	var wet_norm: float = clampf(avg_wetness / 100.0, 0.0, 1.0)
	if _sleeve_mat != null:
		var oid: String = String(equipped_gear.get("outer", ""))
		var base_col := Color(0.18, 0.23, 0.18, 1.0)
		var base_rough: float = 0.92
		if oid != "":
			var gs: Dictionary = ItemRegistry.get_gear_spec(oid)
			if not gs.is_empty():
				base_col = gs.get("tint", base_col)
				base_rough = maxf(0.84, float(gs.get("roughness", base_rough)))
		_sleeve_mat.albedo_color = base_col.darkened(wet_norm * 0.28)
		_sleeve_mat.roughness = clampf(base_rough - wet_norm * 0.18, 0.65, 0.96)

	if _skin_mat != null:
		var gid: String = String(equipped_gear.get("gloves", ""))
		if gid != "":
			var gspec: Dictionary = ItemRegistry.get_gear_spec(gid)
			_skin_mat.albedo_texture = null
			_skin_mat.albedo_color = (gspec.get("tint", Color(0.18, 0.14, 0.11, 1.0)) as Color).darkened(wet_norm * 0.20)
			_skin_mat.roughness = clampf(float(gspec.get("roughness", 0.65)) - wet_norm * 0.18, 0.22, 0.95)
		else:
			_skin_mat.albedo_texture = _base_skin_tex
			_skin_mat.albedo_color = _base_skin_albedo.darkened(wet_norm * 0.08)
			_skin_mat.roughness = clampf(0.58 - wet_norm * 0.16, 0.24, 0.90)


func _apply_grip_pose(grip_kind: String) -> void:
	if _skel == null:
		return
	var curl_1: float = 0.95
	var curl_2: float = 1.05
	var curl_3: float = 0.72
	var thumb_x: float = 0.55
	var thumb_z: float = -0.35
	match grip_kind:
		"cradle":
			curl_1 = 0.38; curl_2 = 0.42; curl_3 = 0.28; thumb_x = 0.22; thumb_z = -0.18
		"hold_box":
			curl_1 = 0.62; curl_2 = 0.68; curl_3 = 0.45; thumb_x = 0.38; thumb_z = -0.25
		"overhand_lantern":
			# Relaxed overhand wrap around top lantern handle (palm down, knuckles up, thumb tucked)
			for finger in ["index", "middle", "ring", "pinky"]:
				_rot_bone_add(finger + "_01_r", Vector3(0.95, 0.0, 0.0))
				_rot_bone_add(finger + "_02_r", Vector3(1.12, 0.0, 0.0))
				_rot_bone_add(finger + "_03_r", Vector3(0.70, 0.0, 0.0))
			_rot_bone_add("thumb_01_r", Vector3(0.45, 0.0, -0.32))
			_rot_bone_add("thumb_02_r", Vector3(0.48, 0.0, -0.16))
			_rot_bone_add("thumb_03_r", Vector3(0.24, 0.0, 0.0))
			_rot_bone_add("hand_r", Vector3(0.08, 0.0, 0.04))
			return
		"pistol", "rifle":
			# Natural trigger-discipline firearm grip: firm lower 3 fingers wrapping grip, thumb tucked along frame!
			for finger in ["middle", "ring", "pinky"]:
				_rot_bone_add(finger + "_01_r", Vector3(1.18, 0.0, 0.0))
				_rot_bone_add(finger + "_02_r", Vector3(1.32, 0.0, 0.0))
				_rot_bone_add(finger + "_03_r", Vector3(0.85, 0.0, 0.0))
			_rot_bone_add("index_01_r", Vector3(0.88, 0.0, 0.0))
			_rot_bone_add("index_02_r", Vector3(1.05, 0.0, 0.0))
			_rot_bone_add("index_03_r", Vector3(0.62, 0.0, 0.0))
			_rot_bone_add("thumb_01_r", Vector3(0.56, 0.0, -0.44))
			_rot_bone_add("thumb_02_r", Vector3(0.58, 0.0, -0.22))
			_rot_bone_add("thumb_03_r", Vector3(0.32, 0.0, 0.0))
			_rot_bone_add("hand_r", Vector3(0.06, 0.0, 0.0))
			return
		"open":
			curl_1 = 0.20; curl_2 = 0.18; curl_3 = 0.10; thumb_x = 0.10; thumb_z = -0.06
		_:
			# handle (flashlight, knife, tools, diesel)
			curl_1 = 1.02; curl_2 = 1.15; curl_3 = 0.75; thumb_x = 0.60; thumb_z = -0.40

	for finger in ["index", "middle", "ring", "pinky"]:
		_rot_bone_add(finger + "_01_r", Vector3(curl_1, 0.0, 0.0))
		_rot_bone_add(finger + "_02_r", Vector3(curl_2, 0.0, 0.0))
		_rot_bone_add(finger + "_03_r", Vector3(curl_3, 0.0, 0.0))
	_rot_bone_add("thumb_01_r", Vector3(thumb_x * 0.55, 0.0, thumb_z))
	_rot_bone_add("thumb_02_r", Vector3(thumb_x, 0.0, thumb_z * 0.4))
	_rot_bone_add("thumb_03_r", Vector3(thumb_x * 0.6, 0.0, 0.0))
	# Slight natural wrist cant bringing fingers up cleanly beneath the item handle
	_rot_bone_add("hand_r", Vector3(-0.18, 0.0, 0.08))


func _rot_bone_add(bname: String, euler_rad: Vector3) -> void:
	_rot_bone_add_on(_skel, bname, euler_rad)


func _rot_bone_add_on(target_skel: Skeleton3D, bname: String, euler_rad: Vector3) -> void:
	if target_skel == null:
		return
	var idx: int = target_skel.find_bone(bname)
	if idx < 0:
		return
	var rest_q: Quaternion = _bone_rest_rots.get(bname, target_skel.get_bone_rest(idx).basis.get_rotation_quaternion())
	target_skel.set_bone_pose_rotation(idx, rest_q * Quaternion.from_euler(euler_rad))


static func _build_static_caches(body_inst: Node3D, skel: Skeleton3D) -> void:
	_cache_built = true
	var r_arm_set := {}
	for bn in RIGHT_ARM_BONES:
		var bi: int = skel.find_bone(bn)
		if bi >= 0:
			r_arm_set[bi] = true
	var sleeve_set := {}
	for bn in SLEEVE_BONES:
		var bi: int = skel.find_bone(bn)
		if bi >= 0:
			sleeve_set[bi] = true
	var l_arm_set := {}
	for bn in LEFT_ARM_BONES:
		var bi: int = skel.find_bone(bn)
		if bi >= 0:
			l_arm_set[bi] = true
	var l_sleeve_set := {}
	for bn in LEFT_SLEEVE_BONES:
		var bi: int = skel.find_bone(bn)
		if bi >= 0:
			l_sleeve_set[bi] = true

	var body_mi: MeshInstance3D = _find_mesh_named(body_inst, "Body")
	if body_mi != null and body_mi.mesh != null:
		_arm_mesh_cache = _extract_weighted_submesh(body_mi.mesh, 0, r_arm_set, ARM_WEIGHT_THRESHOLD)
		_left_arm_mesh_cache = _extract_weighted_submesh(body_mi.mesh, 0, l_arm_set, ARM_WEIGHT_THRESHOLD)

	var jps: PackedScene = ResourceLoader.load(CHAR_BASE + "clothing_jacket.glb") as PackedScene
	if jps != null:
		var jinst: Node3D = jps.instantiate() as Node3D
		var j_mi: MeshInstance3D = _find_mesh_named(jinst, "Cloth_jacket")
		if j_mi != null and j_mi.mesh != null:
			_sleeve_mesh_cache = _extract_weighted_submesh(j_mi.mesh, 0, sleeve_set, 0.50)
			_left_sleeve_mesh_cache = _extract_weighted_submesh(j_mi.mesh, 0, l_sleeve_set, 0.90)
		jinst.free()


static func _extract_weighted_submesh(src_mesh: Mesh, surf_idx: int, allowed_bones: Dictionary, threshold: float) -> ArrayMesh:
	var src: Array = src_mesh.surface_get_arrays(surf_idx)
	var verts: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
	var tans: Variant = src[Mesh.ARRAY_TANGENT]
	var uvs: PackedVector2Array = src[Mesh.ARRAY_TEX_UV]
	var bones: PackedInt32Array = src[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = src[Mesh.ARRAY_WEIGHTS]
	var indices: PackedInt32Array = src[Mesh.ARRAY_INDEX]
	if verts.is_empty() or bones.is_empty() or indices.is_empty():
		return null

	var vcount: int = verts.size()
	var per_v: int = bones.size() / maxi(1, vcount)
	var has_tan: bool = tans is PackedFloat32Array and (tans as PackedFloat32Array).size() >= vcount * 4
	var src_tan: PackedFloat32Array = tans as PackedFloat32Array if has_tan else PackedFloat32Array()

	var remap := PackedInt32Array()
	remap.resize(vcount)
	remap.fill(-1)

	var out_v := PackedVector3Array()
	var out_n := PackedVector3Array()
	var out_t := PackedFloat32Array()
	var out_uv := PackedVector2Array()
	var out_b := PackedInt32Array()
	var out_w := PackedFloat32Array()
	var out_idx := PackedInt32Array()

	var ok_vert := PackedByteArray()
	ok_vert.resize(vcount)
	for v in range(vcount):
		var wsum: float = 0.0
		var b_off: int = v * per_v
		for k in range(per_v):
			if allowed_bones.has(bones[b_off + k]):
				wsum += weights[b_off + k]
		ok_vert[v] = 1 if wsum >= threshold else 0

	for t in range(0, indices.size(), 3):
		var i0: int = indices[t]
		var i1: int = indices[t + 1]
		var i2: int = indices[t + 2]
		if ok_vert[i0] == 0 or ok_vert[i1] == 0 or ok_vert[i2] == 0:
			continue
		for orig_i in [i0, i1, i2]:
			var ni: int = remap[orig_i]
			if ni < 0:
				ni = out_v.size()
				remap[orig_i] = ni
				out_v.append(verts[orig_i])
				out_n.append(norms[orig_i] if orig_i < norms.size() else Vector3.UP)
				out_uv.append(uvs[orig_i] if orig_i < uvs.size() else Vector2.ZERO)
				if has_tan:
					var t_off: int = orig_i * 4
					out_t.append(src_tan[t_off])
					out_t.append(src_tan[t_off + 1])
					out_t.append(src_tan[t_off + 2])
					out_t.append(src_tan[t_off + 3])
				var b_off: int = orig_i * per_v
				for k in range(per_v):
					out_b.append(bones[b_off + k])
					out_w.append(weights[b_off + k])
			out_idx.append(ni)

	if out_idx.is_empty():
		return null

	var dst: Array = []
	dst.resize(Mesh.ARRAY_MAX)
	dst[Mesh.ARRAY_VERTEX] = out_v
	dst[Mesh.ARRAY_NORMAL] = out_n
	dst[Mesh.ARRAY_TEX_UV] = out_uv
	if has_tan:
		dst[Mesh.ARRAY_TANGENT] = out_t
	dst[Mesh.ARRAY_BONES] = out_b
	dst[Mesh.ARRAY_WEIGHTS] = out_w
	dst[Mesh.ARRAY_INDEX] = out_idx

	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, dst)
	return am


static func _find_node_by_class(n: Node, cls_name: String) -> Node:
	if n.get_class() == cls_name:
		return n
	for c in n.get_children():
		var f: Node = _find_node_by_class(c, cls_name)
		if f != null:
			return f
	return null


static func _find_mesh_named(n: Node, target_name: String) -> MeshInstance3D:
	if n is MeshInstance3D and String(n.name) == target_name:
		return n as MeshInstance3D
	for c in n.get_children():
		var f: MeshInstance3D = _find_mesh_named(c, target_name)
		if f != null:
			return f
	return null
