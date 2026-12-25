class_name ThirdPersonPlayer
extends CharacterBody3D

signal jumped(from_crouch: bool)
signal landed(impact_speed: float, fall_height_m: float)
signal landed_heavy(impact_speed: float)
signal crouch_changed(crouching: bool)
signal camera_mode_changed(mode_name: String, is_first_person: bool)

@export var crouch_speed: float = 1.10
@export var walk_speed: float = 1.85
@export var sprint_speed: float = 3.55
@export var jump_velocity: float = 4.65
@export var turn_speed: float = 9.5
@export var mouse_sensitivity: float = 0.0024
@export var capture_mouse_on_ready: bool = true

const CAMERA_MODES: Array = [
	{"name": "FirstPerson", "first_person": true, "offset": Vector3.ZERO, "length": 0.0, "fov": 74.0},
	{"name": "OverShoulder", "first_person": false, "offset": Vector3(0.48, 0.10, 0.0), "length": 2.85, "fov": 62.0},
	{"name": "MediumChase", "first_person": false, "offset": Vector3(0.26, 0.22, 0.0), "length": 3.55, "fov": 65.0},
	{"name": "WideForest", "first_person": false, "offset": Vector3(0.0, 0.42, 0.0), "length": 4.75, "fov": 68.0}
]

const STAND_CAPSULE_H: float = 1.72
const CROUCH_CAPSULE_H: float = 1.12
const STAND_CAM_Y: float = 1.32
const CROUCH_CAM_Y: float = 0.86
const STAND_FP_EYE_Y: float = 1.58
const CROUCH_FP_EYE_Y: float = 1.01
const FP_EYE_FORWARD_M: float = 0.15
const COYOTE_TIME_SEC: float = 0.12
const JUMP_BUFFER_SEC: float = 0.12

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var _cam_mode_idx: int = 1
var _last_tp_mode_idx: int = 1
var _yaw: float = 0.0
var _pitch: float = -0.10
var _was_on_floor: bool = true
var _last_air_vel_y: float = 0.0
var _air_peak_y: float = 0.0
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _bob_phase: float = 0.0
var _cam_land_dip: float = 0.0
var _crouch_blend: float = 0.0
var _crouch_toggled: bool = false
var _mouse_warp_skip: int = 0

# First-person held 3D item viewmodel anchor, articulated hand/sleeve & raise sway
var _fp_item_anchor: Node3D = null
var _fp_prop_holder: Node3D = null
var _fp_muzzle_socket: Marker3D = null
var _fp_torch_socket: Marker3D = null
var _fp_viewmodel: FPViewmodelRig = null
var _held_item_id: String = ""
var _fp_equip_dip: float = 0.0
var _fp_use_kick: float = 0.0
var _damage_shake: float = 0.0
var _strafe_roll: float = 0.0
var stamina: float = 100.0
var max_stamina_cap: float = 100.0
var _sprint_exhausted: bool = false
var _breath_cd: float = 0.0
var ads_fov_override: float = -1.0

var controls_locked: bool = false
var mouse_look_locked: bool = false
var external_speed_mult: float = 1.0
var gear_traction_mult: float = 1.0
var max_climb_angle_deg: float = 46.0
var sprint_locked_by_injury: bool = false
var limp_intensity: float = 0.0

var rig: CharacterRig
var col_shape: CollisionShape3D
var camera_pivot: Node3D
var spring_arm: SpringArm3D
var camera: Camera3D
var flashlight: SpotLight3D
var flashlight_enabled: bool = true

var is_moving_now: bool = false
var is_sprinting_now: bool = false
var is_crouching_now: bool = false
var is_first_person: bool = false
var current_horiz_speed: float = 0.0
var current_slope_deg: float = 0.0


func _ready() -> void:
	InputRebindService.ensure_actions()
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.35

	rig = get_node_or_null("CharacterRig") as CharacterRig
	col_shape = get_node_or_null("CollisionShape3D") as CollisionShape3D
	camera_pivot = get_node_or_null("CameraPivot") as Node3D
	spring_arm = get_node_or_null("CameraPivot/SpringArm3D") as SpringArm3D
	camera = get_node_or_null("CameraPivot/SpringArm3D/ThirdPersonCamera") as Camera3D
	flashlight = get_node_or_null("FlashlightMount/ExplorerFlashlight") as SpotLight3D

	if col_shape != null and col_shape.shape != null:
		col_shape.shape = col_shape.shape.duplicate()

	if camera != null:
		camera.near = 0.05
		_fp_item_anchor = Node3D.new()
		_fp_item_anchor.name = "FPHeldItemAnchor"
		_fp_item_anchor.position = Vector3(0.24, -0.14, -0.49)
		camera.add_child(_fp_item_anchor)
		_fp_prop_holder = Node3D.new()
		_fp_prop_holder.name = "FPPropHolder"
		_fp_item_anchor.add_child(_fp_prop_holder)
		_fp_viewmodel = FPViewmodelRig.new()
		_fp_viewmodel.name = "FPViewmodelRig"
		_fp_item_anchor.add_child(_fp_viewmodel)

	_yaw = rotation.y
	_air_peak_y = global_position.y
	if camera_pivot != null:
		camera_pivot.top_level = true
		camera_pivot.global_position = global_position + Vector3(0.0, STAND_CAM_Y, 0.0)
		camera_pivot.rotation = Vector3(_pitch, _yaw, 0.0)

	_apply_camera_mode()
	var gs := GameSettingsService.get_service()
	if gs.default_perspective == "first_person" and not is_first_person:
		toggle_first_person()
	elif gs.default_perspective == "remember":
		var remember_cfg := ConfigFile.new()
		if remember_cfg.load(GameSettingsService.DEFAULT_CONFIG_PATH) == OK:
			var last_fp: bool = bool(remember_cfg.get_value("camera_runtime", "last_first_person", false))
			if last_fp != is_first_person:
				toggle_first_person()
	if not gs.settings_changed.is_connected(_on_game_settings_changed):
		gs.settings_changed.connect(_on_game_settings_changed)
	if not tree_exiting.is_connected(_on_player_exiting):
		tree_exiting.connect(_on_player_exiting)
	if flashlight != null:
		flashlight.visible = flashlight_enabled

	if capture_mouse_on_ready and not DisplayServer.get_name().contains("headless") and not OS.has_environment("NO_MOUSE_CAPTURE"):
		_mouse_warp_skip = 4
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_player_exiting() -> void:
	var gs := GameSettingsService.get_service()
	if gs.settings_changed.is_connected(_on_game_settings_changed):
		gs.settings_changed.disconnect(_on_game_settings_changed)


func _on_game_settings_changed() -> void:
	_apply_camera_mode()


func set_initial_heading(yaw_rad: float) -> void:
	rotation.y = yaw_rad
	_yaw = yaw_rad
	_air_peak_y = global_position.y
	if camera_pivot != null:
		var cam_y: float = lerpf(STAND_FP_EYE_Y, CROUCH_FP_EYE_Y, _crouch_blend) if is_first_person else lerpf(STAND_CAM_Y, CROUCH_CAM_Y, _crouch_blend)
		camera_pivot.global_position = global_position + Vector3(0.0, cam_y, 0.0)
		camera_pivot.rotation = Vector3(_pitch, _yaw, 0.0)


func apply_origin_shift(shift_vec: Vector3) -> void:
	global_position -= shift_vec
	_air_peak_y -= shift_vec.y
	if camera_pivot != null:
		camera_pivot.global_position -= shift_vec
	if flashlight != null:
		var mount: Node3D = flashlight.get_parent() as Node3D
		if mount != null and mount.top_level:
			mount.global_position -= shift_vec


func set_flashlight_diegetic(has_battery: bool, energy: float, col: Color) -> void:
	var lit: bool = flashlight_enabled and has_battery
	if flashlight != null:
		flashlight.visible = lit
		flashlight.light_energy = energy
		flashlight.light_color = col
	if rig != null:
		rig.set_flashlight_visual_state(lit)
	if _fp_viewmodel != null:
		_fp_viewmodel.set_flashlight_visual_state(lit)


func set_held_item_visual(item_id: String, force_reset: bool = true) -> void:
	if not force_reset and _held_item_id == item_id:
		return
	_held_item_id = item_id
	_fp_equip_dip = 0.20
	_fp_use_kick = 0.0
	if rig != null:
		rig.set_held_item(item_id, true)
	if _fp_prop_holder != null:
		_fp_muzzle_socket = null
		_fp_torch_socket = null
		for ch in _fp_prop_holder.get_children():
			_fp_prop_holder.remove_child(ch)
			ch.queue_free()
		_fp_item_anchor.position = Vector3(0.24, -0.14, -0.49)
		_fp_item_anchor.rotation = Vector3.ZERO
		if item_id != "":
			var fp_prop: Node3D = CharacterRig.build_held_item_mesh(item_id, true)
			if fp_prop != null:
				if item_id == "flashlight" and _fp_viewmodel != null:
					_fp_viewmodel.bind_fp_prop_torch_lens(fp_prop)
				_fp_prop_holder.add_child(fp_prop)
				_fp_muzzle_socket = fp_prop.find_child("MuzzleSocket", true, false) as Marker3D
				_fp_torch_socket = fp_prop.find_child("TorchLensSocket", true, false) as Marker3D
		if _fp_viewmodel != null:
			_fp_viewmodel.set_grip_for_item(item_id)
		_fp_item_anchor.visible = is_first_person and item_id != ""


func get_active_muzzle_world_pos() -> Vector3:
	if is_first_person and _fp_muzzle_socket != null and is_instance_valid(_fp_muzzle_socket):
		return _fp_muzzle_socket.global_position
	if camera != null:
		var fwd := -camera.global_transform.basis.z.normalized()
		return global_position + Vector3(0.0, 1.32, 0.0) + camera.global_transform.basis.x * 0.24 + fwd * 0.72
	return global_position + Vector3(0.0, 1.32, 0.0)


func pulse_held_item_use() -> void:
	_fp_use_kick = 1.0
	if _fp_viewmodel != null:
		_fp_viewmodel.trigger_use_pulse()


func add_camera_shake(amount: float) -> void:
	_damage_shake = clampf(maxf(_damage_shake, amount), 0.0, 1.0)


func toggle_first_person() -> void:
	if is_first_person:
		_cam_mode_idx = _last_tp_mode_idx
	else:
		_last_tp_mode_idx = _cam_mode_idx if _cam_mode_idx > 0 else 1
		_cam_mode_idx = 0
	_apply_camera_mode()


func _unhandled_input(event: InputEvent) -> void:
	if controls_locked:
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not mouse_look_locked:
		if _mouse_warp_skip > 0:
			return
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if mm.relative.length() > 140.0:
			return
		var gs := GameSettingsService.get_service()
		var eff_sens: float = mouse_sensitivity * gs.mouse_sensitivity_mult
		var y_sign: float = -1.0 if gs.invert_y else 1.0
		_yaw -= mm.relative.x * eff_sens
		var min_p: float = deg_to_rad(-82.0) if is_first_person else deg_to_rad(-58.0)
		var max_p: float = deg_to_rad(80.0) if is_first_person else deg_to_rad(52.0)
		_pitch = clampf(_pitch - mm.relative.y * eff_sens * y_sign, min_p, max_p)

	if not mouse_look_locked and not event.is_echo():
		if event.is_action_pressed("crouch_toggle"):
			_crouch_toggled = not _crouch_toggled
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("toggle_first_person"):
			toggle_first_person()
			get_viewport().set_input_as_handled()

	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not mouse_look_locked:
		if not DisplayServer.get_name().contains("headless") and not OS.has_environment("NO_MOUSE_CAPTURE"):
			_mouse_warp_skip = 3
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if event.is_action_pressed("toggle_flashlight"):
		flashlight_enabled = not flashlight_enabled
		if flashlight != null:
			flashlight.visible = flashlight_enabled

	if event.is_action_pressed("toggle_camera_mode"):
		_cam_mode_idx = (_cam_mode_idx + 1) % CAMERA_MODES.size()
		if _cam_mode_idx > 0:
			_last_tp_mode_idx = _cam_mode_idx
		_apply_camera_mode()


func add_camera_impulse(amount: float) -> void:
	_damage_shake = maxf(_damage_shake, clampf(amount, 0.0, 1.8))


func _has_headroom_to_stand() -> bool:
	var space := get_world_3d().direct_space_state
	if space == null:
		return true
	var from_p: Vector3 = global_position + Vector3(0.0, CROUCH_CAPSULE_H * 0.9, 0.0)
	var to_p: Vector3 = global_position + Vector3(0.0, STAND_CAPSULE_H + 0.08, 0.0)
	var q := PhysicsRayQueryParameters3D.create(from_p, to_p)
	q.exclude = [get_rid()]
	return space.intersect_ray(q).is_empty()


func _physics_process(delta: float) -> void:
	if _mouse_warp_skip > 0:
		_mouse_warp_skip -= 1
	if controls_locked:
		is_moving_now = false
		is_sprinting_now = false
		current_horiz_speed = 0.0
		return

	var on_floor_now: bool = is_on_floor()
	if on_floor_now:
		_coyote_timer = COYOTE_TIME_SEC
		_air_peak_y = global_position.y
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)
		_air_peak_y = maxf(_air_peak_y, global_position.y)

	if not mouse_look_locked and Input.is_action_just_pressed("jump"):
		_jump_buffer_timer = JUMP_BUFFER_SEC
	else:
		_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - delta)

	var input_vec := Vector2.ZERO if mouse_look_locked else Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var cam_basis := Basis(Vector3.UP, _yaw)
	var move_dir: Vector3 = (cam_basis * Vector3(input_vec.x, 0.0, input_vec.y)).normalized()

	var sprint_pressed: bool = (not mouse_look_locked) and Input.is_action_pressed("sprint") and move_dir.length_squared() > 0.01
	var ctrl_crouch: bool = (not mouse_look_locked) and Input.is_action_pressed("crouch_hold")
	if sprint_pressed and _crouch_toggled and _has_headroom_to_stand():
		_crouch_toggled = false

	var want_crouch: bool = (_crouch_toggled or ctrl_crouch) and not sprint_pressed
	var next_crouch: bool = want_crouch or (is_crouching_now and not _has_headroom_to_stand())
	if next_crouch != is_crouching_now:
		is_crouching_now = next_crouch
		crouch_changed.emit(is_crouching_now)

	_crouch_blend = lerpf(_crouch_blend, 1.0 if is_crouching_now else 0.0, minf(1.0, 12.0 * delta))
	if col_shape != null and col_shape.shape is CapsuleShape3D:
		var cap := col_shape.shape as CapsuleShape3D
		var target_h: float = lerpf(STAND_CAPSULE_H, CROUCH_CAPSULE_H, _crouch_blend)
		cap.height = target_h
		col_shape.position.y = target_h * 0.5

	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		var was_crouched: bool = is_crouching_now
		if is_crouching_now and _has_headroom_to_stand():
			_crouch_toggled = false
			is_crouching_now = false
			crouch_changed.emit(false)
		velocity.y = jump_velocity * (0.88 if was_crouched else 1.0)
		_coyote_timer = 0.0
		_jump_buffer_timer = 0.0
		on_floor_now = false
		_air_peak_y = global_position.y
		jumped.emit(was_crouched)
	elif not on_floor_now:
		velocity.y -= _gravity * delta
		_last_air_vel_y = velocity.y

	_breath_cd = maxf(0.0, _breath_cd - delta)
	var can_try_sprint: bool = sprint_pressed and not is_crouching_now and not sprint_locked_by_injury and not _sprint_exhausted
	var is_sprinting: bool = can_try_sprint and stamina > 0.5
	var base_speed: float = crouch_speed if is_crouching_now else (sprint_speed if is_sprinting else walk_speed)
	var slope_mult: float = 1.0
	current_slope_deg = 0.0
	if on_floor_now:
		var fn: Vector3 = get_floor_normal()
		current_slope_deg = rad_to_deg(acos(clampf(fn.dot(Vector3.UP), -1.0, 1.0)))
		if move_dir.length_squared() > 0.01 and current_slope_deg > 8.0:
			var slope_dir := Vector3(fn.x, 0.0, fn.z).normalized()
			var along: float = move_dir.dot(slope_dir)
			floor_max_angle = deg_to_rad(clampf(max_climb_angle_deg, 42.0, 58.0))
			var uphill_pen: float = 0.22 / maxf(1.0, gear_traction_mult)
			slope_mult = clampf(1.0 + along * (current_slope_deg / 45.0) * (uphill_pen if along < 0.0 else 0.16), 0.74, 1.12)

	var target_speed: float = base_speed * external_speed_mult * slope_mult
	var accel: float = (10.5 if not is_crouching_now else 8.0) if on_floor_now else 3.8
	var turn_rate_now: float = 0.0

	if move_dir.length_squared() > 0.001:
		velocity.x = move_toward(velocity.x, move_dir.x * target_speed, accel * delta)
		velocity.z = move_toward(velocity.z, move_dir.z * target_speed, accel * delta)
		if is_first_person:
			var diff_fp: float = wrapf(_yaw - rotation.y, -PI, PI)
			turn_rate_now = diff_fp * 10.0
			rotation.y = lerp_angle(rotation.y, _yaw, minf(1.0, 16.0 * delta))
		else:
			var target_yaw: float = atan2(-move_dir.x, -move_dir.z)
			var diff_tp: float = wrapf(target_yaw - rotation.y, -PI, PI)
			turn_rate_now = diff_tp * turn_speed
			rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, turn_speed * delta))
	else:
		var decel: float = 12.5 if on_floor_now else 2.2
		velocity.x = move_toward(velocity.x, 0.0, decel * delta)
		velocity.z = move_toward(velocity.z, 0.0, decel * delta)
		if is_first_person:
			rotation.y = lerp_angle(rotation.y, _yaw, minf(1.0, 14.0 * delta))

	move_and_slide()

	if not _was_on_floor and is_on_floor():
		var impact_spd: float = maxf(0.0, -_last_air_vel_y)
		var fall_h: float = maxf(0.0, _air_peak_y - global_position.y)
		if impact_spd > 1.8 or fall_h > 0.22:
			_cam_land_dip = clampf(impact_spd * 0.022, 0.03, 0.24)
			landed.emit(impact_spd, fall_h)
		if impact_spd > 8.5:
			landed_heavy.emit(impact_spd)
		if rig != null:
			rig.play_land_impact()
		_last_air_vel_y = 0.0
		_air_peak_y = global_position.y
	_was_on_floor = is_on_floor()

	current_horiz_speed = Vector2(velocity.x, velocity.z).length()
	is_moving_now = current_horiz_speed > 0.20
	is_sprinting_now = is_sprinting and is_moving_now
	if is_sprinting_now:
		stamina = maxf(0.0, stamina - delta * 14.0)
		if stamina <= 0.5:
			_sprint_exhausted = true
			if _breath_cd <= 0.0:
				_breath_cd = 3.2
				var p_world := get_parent()
				if p_world != null:
					var wa := p_world.get_node_or_null("WorldAudioController") as WorldAudioController
					if wa != null:
						wa.play_voice_tag("breath_exertion", -5.0, randf_range(0.94, 1.04))
	else:
		var rec_rate: float = 16.0 if is_moving_now else 28.0
		stamina = minf(max_stamina_cap, stamina + delta * rec_rate)
		if _sprint_exhausted and stamina >= minf(24.0, max_stamina_cap * 0.45):
			_sprint_exhausted = false
	var local_mv: Vector2 = input_vec if is_first_person else Vector2(0.0, -1.0 if is_moving_now else 0.0)
	if rig != null:
		rig.update_locomotion(delta, current_horiz_speed, is_on_floor(), is_sprinting, velocity.y, is_crouching_now, local_mv, turn_rate_now)

	var target_roll: float = (-local_mv.x * deg_to_rad(1.3)) if (is_first_person and ads_fov_override <= 0.0 and on_floor_now) else 0.0
	_strafe_roll = lerpf(_strafe_roll, target_roll, minf(1.0, 9.0 * delta))
	_update_camera_and_flashlight(delta, current_horiz_speed, is_sprinting)


func _update_camera_and_flashlight(delta: float, horiz_speed: float, is_sprinting: bool) -> void:
	_cam_land_dip = lerpf(_cam_land_dip, 0.0, minf(1.0, 10.0 * delta))
	_fp_equip_dip = lerpf(_fp_equip_dip, 0.0, minf(1.0, 8.5 * delta))
	_fp_use_kick = lerpf(_fp_use_kick, 0.0, minf(1.0, 12.0 * delta))
	_damage_shake = lerpf(_damage_shake, 0.0, minf(1.0, 7.5 * delta))

	if horiz_speed > 0.25 and is_on_floor():
		var bob_rate: float = 11.8 if is_sprinting else (5.4 if is_crouching_now else 7.4)
		_bob_phase += delta * bob_rate * clampf(horiz_speed / (sprint_speed if is_sprinting else walk_speed), 0.55, 1.25)

	var gs_cam := GameSettingsService.get_service()
	var bob_scale: float = gs_cam.camera_bob_scale
	var bob_amp: float = ((0.040 if is_sprinting else (0.012 if is_crouching_now else 0.022)) if is_first_person else (0.032 if is_sprinting else (0.010 if is_crouching_now else 0.018))) * bob_scale
	var cam_bob_y: float = absf(cos(_bob_phase)) * bob_amp if (horiz_speed > 0.25 and is_on_floor()) else 0.0

	if camera_pivot != null:
		var base_cam_y: float = lerpf(STAND_FP_EYE_Y, CROUCH_FP_EYE_Y, _crouch_blend) if is_first_person else lerpf(STAND_CAM_Y, CROUCH_CAM_Y, _crouch_blend)
		# Anatomical neck-arc forward offset when looking down keeps chest/jeans/boots visible
		# cleanly without clipping inside open front jacket lapels.
		var look_down_arc: float = maxf(0.0, -_pitch - 0.32) * 0.15
		var fp_fwd: Vector3 = (Basis(Vector3.UP, _yaw) * Vector3(0.0, 0.0, -(FP_EYE_FORWARD_M + look_down_arc))) if is_first_person else Vector3.ZERO
		var pivot_target: Vector3 = global_position + fp_fwd + Vector3(0.0, base_cam_y + cam_bob_y - _cam_land_dip * bob_scale, 0.0)
		var follow_spd: float = 28.0 if is_first_person else 16.0
		camera_pivot.global_position = camera_pivot.global_position.lerp(pivot_target, minf(1.0, follow_spd * delta))
		var shake_t: float = Time.get_ticks_msec() * 0.045
		var shake_p: float = sin(shake_t * 1.13) * _damage_shake * 0.055 * bob_scale
		var shake_y: float = cos(shake_t * 0.89) * _damage_shake * 0.042 * bob_scale
		var shake_r: float = sin(shake_t * 1.47) * _damage_shake * 0.048 * bob_scale
		camera_pivot.rotation = Vector3(_pitch + shake_p, _yaw + shake_y, shake_r + _strafe_roll)

	if camera != null:
		var cfg: Dictionary = CAMERA_MODES[_cam_mode_idx]
		var fov_delta: float = 5.0 if (is_sprinting and horiz_speed > 2.5) else (-2.5 if is_crouching_now else 0.0)
		var target_fov: float = ads_fov_override if ads_fov_override > 0.0 else clampf(float(cfg["fov"]) + gs_cam.fov_offset_deg + fov_delta, 48.0, 105.0)
		var fov_rate: float = 12.0 if ads_fov_override > 0.0 else 6.5
		camera.fov = lerpf(camera.fov, target_fov, minf(1.0, fov_rate * delta))

	if _fp_item_anchor != null and _fp_item_anchor.visible:
		var t_idle: float = Time.get_ticks_msec() * 0.0018
		var mv_scale: float = clampf(horiz_speed / walk_speed, 0.0, 2.2)
		var is_ads: bool = (ads_fov_override > 0.0) and (_held_item_id in ["pistol", "rifle"])
		var bob_mul: float = 0.22 if is_ads else 1.0
		var bob_x: float = (sin(_bob_phase * 0.5) * (0.044 if is_sprinting else 0.024) * minf(1.0, mv_scale) if horiz_speed > 0.25 else sin(t_idle) * 0.005) * bob_mul
		var bob_y: float = (absf(cos(_bob_phase)) * (0.042 if is_sprinting else 0.022) * minf(1.0, mv_scale) if horiz_speed > 0.25 else cos(t_idle * 0.8) * 0.005) * bob_mul
		var stride_fwd: float = (sin(_bob_phase) * (0.028 if is_sprinting else 0.012) * minf(1.0, mv_scale) if horiz_speed > 0.25 else 0.0) * bob_mul
		var base_anchor: Vector3 = Vector3(0.24, -0.14, -0.49)
		if _held_item_id == "flashlight":
			base_anchor = Vector3(0.24, -0.26, -0.44)
		elif is_ads:
			base_anchor = Vector3(0.0, -0.068, -0.34) if _held_item_id == "rifle" else Vector3(0.0, -0.056, -0.38)
		var tgt_anchor := base_anchor + Vector3(
			bob_x,
			bob_y - _fp_equip_dip - _cam_land_dip * 0.45 * bob_mul + _fp_use_kick * 0.035,
			-_fp_use_kick * 0.055 + stride_fwd
		)
		_fp_item_anchor.position = _fp_item_anchor.position.lerp(tgt_anchor, minf(1.0, 14.0 * delta))
		_fp_item_anchor.rotation = _fp_item_anchor.rotation.lerp(Vector3(-_fp_equip_dip * 1.4 + _fp_use_kick * 0.20 + stride_fwd * 1.4, 0.0, -bob_x * 2.4), minf(1.0, 14.0 * delta))
		if _fp_viewmodel != null:
			_fp_viewmodel.update_state(delta, horiz_speed > 0.25, is_sprinting)

	if flashlight != null:
		var mount: Node3D = flashlight.get_parent() as Node3D
		if mount != null:
			var sway_x: float = sin(_bob_phase * 0.5) * (0.024 if is_sprinting else (0.008 if is_crouching_now else 0.014)) if horiz_speed > 0.3 else sin(Time.get_ticks_msec() * 0.0012) * 0.004
			var sway_y: float = absf(cos(_bob_phase)) * (0.032 if is_sprinting else (0.010 if is_crouching_now else 0.020)) if horiz_speed > 0.3 else 0.004
			if is_first_person:
				var aim_rot := Basis.from_euler(Vector3(_pitch + sway_x * 0.35, _yaw, 0.0))
				if _held_item_id == "flashlight" and _fp_torch_socket != null and is_instance_valid(_fp_torch_socket):
					mount.global_position = _fp_torch_socket.global_position + (-aim_rot.z * 0.04)
				else:
					var eye_y: float = lerpf(STAND_FP_EYE_Y, CROUCH_FP_EYE_Y, _crouch_blend) - 0.08
					var hand_off: Vector3 = Basis(Vector3.UP, _yaw) * Vector3(-0.18 + sway_x, eye_y + sway_y - _cam_land_dip * 0.5, -0.78)
					mount.global_position = global_position + hand_off
				mount.global_transform.basis = mount.global_transform.basis.slerp(aim_rot, minf(1.0, 22.0 * delta))
			else:
				var rel_yaw: float = clampf(wrapf(_yaw - rotation.y, -PI, PI), -deg_to_rad(58.0), deg_to_rad(58.0))
				var beam_yaw: float = rotation.y + rel_yaw
				var aim_rot := Basis.from_euler(Vector3(_pitch + sway_x * 0.5, beam_yaw, 0.0))
				var lens_pos: Vector3 = global_position + Vector3(0.0, lerpf(1.36, 0.94, _crouch_blend), 0.0)
				if rig != null:
					lens_pos = rig.get_hand_torch_lens_world_pos() if _held_item_id == "flashlight" else rig.get_shoulder_lens_world_pos()
				mount.global_position = lens_pos + (-aim_rot.z * 0.08)
				mount.global_transform.basis = mount.global_transform.basis.slerp(aim_rot, minf(1.0, 14.0 * delta))


func _apply_camera_mode() -> void:
	var cfg: Dictionary = CAMERA_MODES[_cam_mode_idx]
	is_first_person = bool(cfg.get("first_person", false))
	if rig != null:
		rig.set_first_person_mode(is_first_person)
	if _fp_item_anchor != null:
		_fp_item_anchor.visible = is_first_person and _held_item_id != ""
	if spring_arm != null:
		spring_arm.position = cfg["offset"]
		spring_arm.spring_length = float(cfg["length"])
	if camera != null:
		camera.fov = clampf(float(cfg["fov"]) + GameSettingsService.get_service().fov_offset_deg, 48.0, 105.0)
	if is_first_person:
		_pitch = clampf(_pitch, deg_to_rad(-82.0), deg_to_rad(80.0))
	else:
		_pitch = clampf(_pitch, deg_to_rad(-58.0), deg_to_rad(52.0))
	if _held_item_id != "":
		set_held_item_visual(_held_item_id, true)
	if is_inside_tree():
		var rcfg := ConfigFile.new()
		rcfg.load(GameSettingsService.DEFAULT_CONFIG_PATH)
		rcfg.set_value("camera_runtime", "last_first_person", is_first_person)
		rcfg.save(GameSettingsService.DEFAULT_CONFIG_PATH)
	camera_mode_changed.emit(String(cfg["name"]), is_first_person)
