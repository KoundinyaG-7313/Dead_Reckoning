class_name ColdOpenSequence
extends CanvasLayer

signal cold_open_finished(escape_seconds: float, final_health: float)

enum Stage {
	SHOT_CONVOY_DRIVE,
	SHOT_CAB_BRIEFING,
	SHOT_CONTACT_CRASH,
	SHOT_WAKE_CAB,
	SHOT_FALLEN_BAY,
	SHOT_TITLE_HANDOFF,
	CUTOFF_DONE,
}

# Real-time 6-shot animated opening film (~33.5s):
# Shots 0-2 play on an isolated moving Cascade highway stage (real driving speed, trees rushing past,
# Woodland Being standing in high-beams, violent swerve + power-pole impact + hard cut to black).
# Shots 3-5 wake inside the REAL wrecked Km 0 OD-green truck past dead teammates, exit the open doors,
# hit DEAD RECKONING title, and glide straight into the player camera. Press [Space]/[Esc] to skip.
const SHOT_DURS: Array[float] = [5.5, 5.7, 5.0, 6.2, 5.8, 5.3]
const DRIVE_STAGE_Y: float = 340.0
const ROAD_SPEED_MPS: float = 26.0
const LOOP_LEN_M: float = 160.0

var stage: int = Stage.SHOT_CONVOY_DRIVE
var escape_timer_sec: float = 0.0
var is_active: bool = true

var _player: ThirdPersonPlayer
var _inventory: SurvivalInventory
var _delta_store: ChunkDeltaStore
var _audio: WorldAudioController
var _crash_origin: Vector3 = Vector3.ZERO
var _exit_world_pos: Vector3 = Vector3.ZERO
var _van_node: Node3D

# Temporary animated driving highway stage (destroyed right after Shot 2 blackout!)
var _drive_stage: Node3D = null
var _drive_van: Node3D = null
var _drive_props: Array[Node3D] = []
var _drive_being: Node3D = null
var _drive_strobe_a: OmniLight3D = null
var _drive_strobe_b: OmniLight3D = null
var _drive_flash: OmniLight3D = null
var _drive_cam: Camera3D = null

var _shot_idx: int = 0
var _shot_t: float = 0.0
var _orig_fov: float = 68.0
var _crash_sfx_fired: bool = false
var _storm_swelled: bool = false
var _drive_z_accum: float = 0.0

var _fade_rect: ColorRect
var _lid_top: ColorRect
var _lid_bot: ColorRect
var _bar_top: ColorRect
var _bar_bot: ColorRect
var _title_box: VBoxContainer
var _subtitle_box: PanelContainer
var _speaker_lbl: Label
var _sub_lbl: Label
var _skip_lbl: Label


func setup(p_player: ThirdPersonPlayer, p_inv: SurvivalInventory, p_store: ChunkDeltaStore, crash_local_origin: Vector3, exit_local_pos: Vector3, skip_immediate: bool = false, p_audio: WorldAudioController = null) -> void:
	_player = p_player
	_inventory = p_inv
	_delta_store = p_store
	_audio = p_audio
	_crash_origin = crash_local_origin
	_exit_world_pos = exit_local_pos
	layer = 14

	_build_ui()

	if skip_immediate or (_delta_store != null and _delta_store.cold_open_completed):
		force_complete_immediately()
		return

	_locate_live_van_nodes()
	_build_driving_stage()

	if _player != null:
		_player.controls_locked = true
		_player.visible = true
		_player.global_position = _get_van_exit_pos()
		if _player.camera != null:
			_orig_fov = _player.camera.fov
		if _player.spring_arm != null:
			_player.spring_arm.position = Vector3.ZERO
			_player.spring_arm.spring_length = 0.0
		if _player.rig != null:
			_player.rig.set_first_person_mode(false)
			_player.rig.play_locomotion(0.0, true, false, false, 0.0, true)

	if _audio != null:
		_audio.force_sheltered = false

	_enter_shot(0)


func force_complete_immediately() -> void:
	is_active = false
	stage = Stage.CUTOFF_DONE
	_destroy_driving_stage()
	if _audio != null:
		_audio.force_sheltered = false
	if _player != null:
		_player.visible = true
		_player.global_position = _get_van_exit_pos()
		if _player.camera != null:
			_player.camera.fov = _orig_fov
			_player.camera.current = true
		_player._apply_camera_mode()
		_player.controls_locked = false
		if _player.camera_pivot != null:
			_player.camera_pivot.global_position = _player.global_position + Vector3(0.0, 1.32, 0.0)
			_player.camera_pivot.rotation = Vector3(_player._pitch, _player._yaw, 0.0)
		if not DisplayServer.get_name().contains("headless") and not OS.has_environment("NO_MOUSE_CAPTURE"):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if _delta_store != null and not _delta_store.cold_open_completed:
		_delta_store.cold_open_completed = true
		_delta_store.cold_open_escape_sec = 0.0
	if _inventory != null:
		_inventory.apply_cold_open_escape_time(0.0)
	cold_open_finished.emit(escape_timer_sec, _inventory.health if _inventory != null else 100.0)
	visible = false
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if not is_active:
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not event.is_echo():
		var kc := (event as InputEventKey).keycode
		if kc == KEY_SPACE or kc == KEY_ESCAPE or kc == KEY_ENTER:
			get_viewport().set_input_as_handled()
			force_complete_immediately()


func _build_driving_stage() -> void:
	var pw := get_parent()
	if pw == null:
		return
	_drive_stage = Node3D.new()
	_drive_stage.name = "CutsceneDrivingStage"
	_drive_stage.position = Vector3(0.0, DRIVE_STAGE_Y, 0.0)
	pw.add_child(_drive_stage)

	# Dark wet asphalt highway strip (160m long)
	var road_mat := StandardMaterial3D.new()
	road_mat.albedo_color = Color(0.07, 0.075, 0.08)
	road_mat.roughness = 0.34
	road_mat.metallic_specular = 0.65
	var road := MeshInstance3D.new()
	var rbox := BoxMesh.new(); rbox.size = Vector3(11.0, 0.2, LOOP_LEN_M)
	road.mesh = rbox; road.position = Vector3(0.0, -0.1, 0.0); road.material_override = road_mat
	_drive_stage.add_child(road)

	var shoulder_mat := StandardMaterial3D.new()
	shoulder_mat.albedo_color = Color(0.04, 0.05, 0.035); shoulder_mat.roughness = 0.95
	for sx in [-12.0, 12.0]:
		var sh := MeshInstance3D.new()
		var sb := BoxMesh.new(); sb.size = Vector3(14.0, 0.22, LOOP_LEN_M)
		sh.mesh = sb; sh.position = Vector3(sx, -0.14, 0.0); sh.material_override = shoulder_mat
		_drive_stage.add_child(sh)

	# Dashed yellow centerline + rushing pine trees + guardrail posts
	var line_mat := StandardMaterial3D.new()
	line_mat.albedo_color = Color(0.66, 0.50, 0.14); line_mat.roughness = 0.58
	var guard_mat := StandardMaterial3D.new()
	guard_mat.albedo_color = Color(0.24, 0.25, 0.26); guard_mat.roughness = 0.55; guard_mat.metallic = 0.55
	var pine_mesh: Mesh = null
	var pine_ps := ResourceLoader.load("res://assets/models/trees_hd/baked/pnw_fir_01.res")
	if pine_ps is Mesh:
		pine_mesh = pine_ps as Mesh
	for i in range(20):
		var zp := -LOOP_LEN_M * 0.5 + float(i) * (LOOP_LEN_M / 20.0)
		var prop_row := Node3D.new()
		prop_row.position = Vector3(0.0, 0.0, zp)
		_drive_stage.add_child(prop_row)
		var stripe := MeshInstance3D.new()
		var sm := BoxMesh.new(); sm.size = Vector3(0.16, 0.02, 3.0)
		stripe.mesh = sm; stripe.position = Vector3(0.0, 0.015, 0.0); stripe.material_override = line_mat
		prop_row.add_child(stripe)
		for side in [-1.0, 1.0]:
			var post := MeshInstance3D.new()
			var pm := BoxMesh.new(); pm.size = Vector3(0.16, 0.85, 0.16)
			post.mesh = pm; post.position = Vector3(side * 5.2, 0.42, 0.0); post.material_override = guard_mat
			prop_row.add_child(post)
			var rail := MeshInstance3D.new()
			var rm := BoxMesh.new(); rm.size = Vector3(0.08, 0.28, LOOP_LEN_M / 20.0 + 0.1)
			rail.mesh = rm; rail.position = Vector3(side * 5.1, 0.62, 0.0); rail.material_override = guard_mat
			prop_row.add_child(rail)
			var tr_n: Node3D
			if pine_mesh != null:
				var mi := MeshInstance3D.new(); mi.mesh = pine_mesh
				mi.scale = Vector3.ONE * (0.95 + float(i % 4) * 0.18)
				tr_n = mi
			else:
				var mi := MeshInstance3D.new(); var cm := CylinderMesh.new()
				cm.top_radius = 0.0; cm.bottom_radius = 2.6; cm.height = 14.0
				mi.mesh = cm; mi.position.y = 7.0; tr_n = mi
			var lateral_base: float = 13.0 if side > 0.0 else 7.2
			tr_n.position = Vector3(side * (lateral_base + float((i * 7) % 5)), 0.0, float((i % 3) - 1) * 1.4)
			tr_n.rotation.y = float(i) * 1.3
			prop_row.add_child(tr_n)
		_drive_props.append(prop_row)

	# Full OD-green military transport moving forward along -Z
	_drive_van = Node3D.new()
	_drive_van.name = "DrivingMilVan"
	_drive_van.position = Vector3(1.6, 0.0, 0.0)
	_drive_stage.add_child(_drive_van)

	var vps := ResourceLoader.load("res://assets/models/vehicles/cargo_van.glb") as PackedScene
	if vps != null:
		var vi := vps.instantiate() as Node3D
		vi.rotation.y = -PI * 0.5 # front (-X) faces -Z highway forward!
		_drive_van.add_child(vi)
		VehicleWeathering.paint_military_transport(vi)
	# Seats: upright driving posture during Shots 0-1 (Miller driving -0.47, player passenger +0.47)
	var dummy_squad := [
		{"id": "drv_m", "outfit": "squad", "pose": "seated_drive", "tag": "Driver", "pickup_id": "cs_d", "loot": "medkit", "obs": ""},
		{"id": "drv_p", "outfit": "squad", "pose": "seated_drive", "tag": "Passenger", "pickup_id": "cs_p", "loot": "medkit", "obs": ""},
	]
	PosedBodyBuilder.spawn_posed_body_vignette(_drive_van, Vector3(-0.47, 0.34, -1.32), PI, dummy_squad[0], 90)
	var pass_holder := Node3D.new()
	pass_holder.name = "DrivePassengerDummy"
	_drive_van.add_child(pass_holder)
	PosedBodyBuilder.spawn_posed_body_vignette(pass_holder, Vector3(0.47, 0.36, -1.32), PI, dummy_squad[1], 91)

	# Headlights cutting dark rain fog along -Z + green cab glow + roof strobe!
	for hx in [-0.78, 0.78]:
		var sp := SpotLight3D.new()
		sp.position = Vector3(hx, 0.92, -2.98)
		sp.light_color = Color(1.0, 0.94, 0.80)
		sp.light_energy = 16.0
		sp.light_volumetric_fog_energy = 7.5
		sp.spot_range = 65.0
		sp.spot_angle = 36.0
		sp.shadow_enabled = true
		_drive_van.add_child(sp)
	var dash_lt := OmniLight3D.new()
	dash_lt.position = Vector3(0.0, 1.65, -1.55)
	dash_lt.light_color = Color(0.28, 0.78, 0.56)
	dash_lt.light_energy = 1.6
	dash_lt.omni_range = 3.2
	_drive_van.add_child(dash_lt)

	_drive_strobe_a = OmniLight3D.new()
	_drive_strobe_a.position = Vector3(-0.48, 2.95, -0.95)
	_drive_strobe_a.light_color = Color(1.0, 0.48, 0.08); _drive_strobe_a.light_energy = 3.8
	_drive_strobe_a.light_volumetric_fog_energy = 3.0; _drive_strobe_a.omni_range = 16.0
	_drive_van.add_child(_drive_strobe_a)

	_drive_strobe_b = OmniLight3D.new()
	_drive_strobe_b.position = Vector3(0.48, 2.95, -0.95)
	_drive_strobe_b.light_color = Color(1.0, 0.12, 0.08); _drive_strobe_b.light_energy = 3.2
	_drive_strobe_b.light_volumetric_fog_energy = 2.6; _drive_strobe_b.omni_range = 14.0
	_drive_van.add_child(_drive_strobe_b)

	_drive_flash = OmniLight3D.new()
	_drive_flash.position = Vector3(0.0, 1.6, -4.5)
	_drive_flash.light_color = Color(0.65, 0.85, 1.0); _drive_flash.light_energy = 0.0; _drive_flash.omni_range = 28.0
	_drive_stage.add_child(_drive_flash)

	# Woodland Being waiting dead-still in the headlights center-lane for Shot 2!
	var bps := ResourceLoader.load("res://assets/models/entities/woodland_being_hd.glb") as PackedScene
	if bps != null:
		_drive_being = bps.instantiate() as Node3D
		_drive_being.scale = Vector3(0.95, 1.12, 0.95)
		_drive_being.position = Vector3(1.1, 0.0, -56.0)
		_drive_being.visible = false
		for mi in _drive_being.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if m.mesh != null:
				for s in range(m.mesh.get_surface_count()):
					var mat := StandardMaterial3D.new()
					mat.albedo_color = Color(0.24, 0.22, 0.19); mat.roughness = 0.88; mat.rim_enabled = true; mat.rim = 0.25
					m.set_surface_override_material(s, mat)
		_drive_stage.add_child(_drive_being)

	_drive_cam = Camera3D.new()
	_drive_cam.fov = 44.0
	_drive_cam.near = 0.08
	_drive_cam.far = 220.0
	_drive_stage.add_child(_drive_cam)
	_drive_cam.current = true


func _destroy_driving_stage() -> void:
	if _drive_stage != null and is_instance_valid(_drive_stage):
		_drive_stage.queue_free()
	_drive_stage = null
	_drive_van = null
	_drive_cam = null
	_drive_props.clear()
	if _player != null and _player.camera != null:
		_player.camera.current = true


func _process(delta: float) -> void:
	if not is_active:
		return
	escape_timer_sec += delta
	_shot_t += delta

	if _shot_idx >= SHOT_DURS.size():
		force_complete_immediately()
		return

	var dur: float = SHOT_DURS[_shot_idx]
	var raw_u: float = clampf(_shot_t / dur, 0.0, 1.0)
	var u: float = raw_u * raw_u * (3.0 - 2.0 * raw_u)

	# Scroll highway & strobe roof lights during Shots 0-2
	if _shot_idx <= 2 and _drive_stage != null:
		var spd: float = ROAD_SPEED_MPS
		if _shot_idx == 2 and raw_u > 0.62:
			spd = ROAD_SPEED_MPS * clampf(1.0 - (raw_u - 0.62) / 0.25, 0.18, 1.0)
		_drive_z_accum += spd * delta
		for pr in _drive_props:
			pr.position.z += spd * delta
			if pr.position.z > LOOP_LEN_M * 0.5:
				pr.position.z -= LOOP_LEN_M
		if _drive_van != null:
			_drive_van.position.y = sin(_drive_z_accum * 0.85) * 0.032 + sin(_drive_z_accum * 2.1) * 0.012
			_drive_van.rotation = Vector3(sin(_drive_z_accum * 0.5) * 0.008, 0.0, sin(_drive_z_accum * 0.42) * 0.012)
		if _drive_strobe_a != null and _drive_strobe_b != null:
			var st_pulse := sin(escape_timer_sec * 8.0)
			_drive_strobe_a.light_energy = 4.2 if st_pulse > 0.0 else 0.3
			_drive_strobe_b.light_energy = 4.0 if st_pulse <= 0.0 else 0.3

		if _shot_idx == 0:
			# Wide rolling exterior convoy chase shot showing the entire OD-green truck, rain pines & strobe!
			_drive_cam.fov = lerpf(46.0, 42.0, u)
			_drive_cam.global_position = _drive_stage.global_position + Vector3(lerpf(9.6, 7.6, u), lerpf(2.25, 2.70, u), lerpf(7.8, -6.4, u))
			_drive_cam.look_at(_drive_van.global_position + Vector3(0.0, 1.35, -0.4), Vector3.UP)
			_fade_rect.color.a = clampf(1.0 - (_shot_t / 1.1), 0.0, 1.0)
		elif _shot_idx == 1:
			# Inside the moving cab (at DriverEyeMarker coords): pan from Sgt. Miller at the wheel out onto the foggy highway!
			var pass_node := _drive_van.get_node_or_null("DrivePassengerDummy") as Node3D
			if pass_node != null: pass_node.visible = false
			_drive_cam.fov = 66.0
			_drive_cam.global_position = _drive_van.global_position + Vector3(0.44, 1.48, -1.24)
			var miller_look := Vector3(-0.47, 1.36, -1.36)
			var road_look := Vector3(-0.12, 1.34, -14.0)
			var pan_t := clampf((u - 0.10) / 0.72, 0.0, 1.0)
			var pan_s := pan_t * pan_t * (3.0 - 2.0 * pan_t)
			_drive_cam.look_at(_drive_van.global_position + miller_look.lerp(road_look, pan_s), Vector3.UP)
			_fade_rect.color.a = 0.0
		elif _shot_idx == 2:
			var pass_node2 := _drive_van.get_node_or_null("DrivePassengerDummy") as Node3D
			if pass_node2 != null: pass_node2.visible = true
			# Contact & Crash! Clear windshield view of Woodland Being standing in high-beams -> swerve -> BLACK!
			_drive_cam.fov = lerpf(48.0, 56.0, u)
			if _drive_being != null:
				_drive_being.visible = true
				_drive_being.position = Vector3(1.4, 0.0, lerpf(-34.0, -9.0, minf(1.0, raw_u * 1.35)))
			var swerve: float = maxf(0.0, (raw_u - 0.56) / 0.30)
			if _drive_van != null and swerve > 0.0:
				var sw_c := clampf(swerve, 0.0, 1.0)
				_drive_van.position.x = 1.6 - sw_c * 2.8
				_drive_van.rotation.y = sw_c * 0.42
				_drive_van.rotation.z = sw_c * 0.28
			var shake := Vector3.ZERO
			if raw_u > 0.58:
				var mag := 0.14 * clampf((raw_u - 0.58) * 4.0, 0.0, 1.0)
				shake = Vector3(sin(escape_timer_sec * 47.0) * mag, cos(escape_timer_sec * 53.0) * mag, 0.0)
				if not _crash_sfx_fired:
					_crash_sfx_fired = true
					if _audio != null:
						_audio.play_world_sfx_3d("van_door_kick", _crash_origin, 6.0)
						_audio.play_world_sfx_3d("land_heavy", _crash_origin, 5.0)
						_audio.play_world_sfx_3d("breaker_throw", _crash_origin, 4.0)
				if _drive_flash != null:
					_drive_flash.light_energy = 18.0 if (raw_u > 0.68 and raw_u < 0.78) else 0.0
			_drive_cam.global_position = _drive_van.global_position + Vector3(0.0, 1.54, -2.15) + shake
			_drive_cam.look_at(_drive_van.global_position + Vector3(-0.1, 1.24, -18.0), Vector3.UP)
			# Hard cut to black after impact
			_fade_rect.color.a = 1.0 if raw_u > 0.78 else 0.0
	else:
		# Shots 3-5 inside/around REAL Km 0 wrecked OD-green truck with dead squadmates inside!
		if _drive_stage != null:
			_destroy_driving_stage()
		if _player != null and _player.camera_pivot != null:
			if _shot_idx == 3:
				# Eyelid blink wake-up INSIDE the wrecked cab looking left at dead Sgt. Miller!
				_fade_rect.color.a = clampf(1.0 - (_shot_t / 1.4), 0.0, 1.0)
				var blink := sin(clampf(_shot_t / 2.2, 0.0, 1.0) * PI * 2.0) * 0.14 if _shot_t < 2.2 else 0.0
				var open_lid := clampf((_shot_t - 0.5) / 2.0, 0.0, 1.0)
				var lid_h := clampf(0.46 * (1.0 - open_lid) + maxf(0.0, blink), 0.0, 0.50)
				_lid_top.anchor_bottom = lid_h
				_lid_bot.anchor_top = 1.0 - lid_h
				var cab_p := _get_van_marker_local_world("DriverEyeMarker", _crash_origin + Vector3(0.0, 1.45, 0.0))
				var miller_p := _van_node.to_global(Vector3(-1.26, 1.32, 0.44)) if _van_node != null else _crash_origin
				var windshield_p := _van_node.to_global(Vector3(-4.2, 1.24, 0.12)) if _van_node != null else _crash_origin + Vector3.FORWARD * 4.0
				_player.camera_pivot.global_position = cab_p
				# Wake looking out windshield, then slowly turn left onto dead Sgt. Miller!
				var look_target := windshield_p.lerp(miller_p, clampf(u * 1.4, 0.0, 1.0))
				_player.camera_pivot.look_at(look_target, Vector3.UP)
				if _player.camera != null: _player.camera.fov = 52.0
			elif _shot_idx == 4:
				_lid_top.anchor_bottom = 0.0; _lid_bot.anchor_top = 1.0
				if not _storm_swelled:
					_storm_swelled = true
					if _audio != null:
						_audio.force_sheltered = false
						_audio.play_world_sfx_3d("van_door_open", _crash_origin, 3.0)
				# Dolly straight back through the cargo bay past Reyes & Chen out the open rear barn doors!
				var p0 := _van_node.to_global(Vector3(-0.2, 1.42, 0.0)) if _van_node != null else _crash_origin + Vector3(0.0, 1.4, 0.0)
				var p1 := _van_node.to_global(Vector3(4.9, 1.52, -0.35)) if _van_node != null else _crash_origin + Vector3(0.0, 1.5, 4.5)
				var lk := _van_node.to_global(Vector3(1.85, 0.92, 0.05)) if _van_node != null else _crash_origin
				_player.camera_pivot.global_position = p0.lerp(p1, u)
				_player.camera_pivot.look_at(lk, Vector3.UP)
				if _player.camera != null: _player.camera.fov = 48.0
			elif _shot_idx == 5:
				# Final title hit + smooth glide into live gameplay camera!
				var p_pos := _get_van_exit_pos()
				var yaw_f := Basis(Vector3.UP, _player._yaw)
				var from_p := _van_node.to_global(Vector3(-3.8, 2.35, -5.8)) if _van_node != null else p_pos + Vector3(3.0, 2.8, 5.5)
				var to_p := p_pos + Vector3(0.0, 1.48, 0.0) + (yaw_f * Vector3(0.0, 0.0, 2.4))
				var look_from := _van_node.to_global(Vector3(0.5, 1.25, 0.0)) if _van_node != null else _crash_origin
				var look_to := p_pos + Vector3(0.0, 1.32, 0.0) + (yaw_f * Vector3(0.0, 0.0, -5.0))
				_player.camera_pivot.global_position = from_p.lerp(to_p, u)
				_player.camera_pivot.look_at(look_from.lerp(look_to, u), Vector3.UP)
				if _player.camera != null: _player.camera.fov = lerpf(44.0, _orig_fov, u)
				# Retract letterbox bars across final 2.0s
				var bar_pct: float = 0.115
				if raw_u > 0.58:
					var r := clampf((raw_u - 0.58) / 0.42, 0.0, 1.0)
					bar_pct = lerpf(0.115, 0.0, r * r * (3.0 - 2.0 * r))
				_bar_top.anchor_bottom = bar_pct
				_bar_bot.anchor_top = 1.0 - bar_pct

	# Title card only on Shot 5 (classic thriller cold-open payoff!)
	if _title_box != null:
		if _shot_idx == 5:
			_title_box.visible = true
			_title_box.modulate.a = minf(clampf(_shot_t / 0.9, 0.0, 1.0), clampf((dur - _shot_t) / 1.1, 0.0, 1.0))
		else:
			_title_box.visible = false

	# Subtitles fade cleanly
	if _subtitle_box != null:
		var s_in := clampf(_shot_t / 0.45, 0.0, 1.0)
		var s_out := clampf((dur - _shot_t) / 0.45, 0.0, 1.0)
		_subtitle_box.modulate.a = minf(s_in, s_out)
		_subtitle_box.visible = UISettingsState.get_state().subtitles_enabled and _sub_lbl.text != ""

	if _shot_t >= dur:
		_shot_idx += 1
		if _shot_idx >= SHOT_DURS.size():
			force_complete_immediately()
		else:
			_enter_shot(_shot_idx)


func _enter_shot(idx: int) -> void:
	_shot_idx = idx
	_shot_t = 0.0
	stage = idx
	var inp := InputRebindService.get_service()
	var lines := [
		["OCT 24, 1998 · 21:38 PDT · CASCADE SECTOR 04", "Three days after District 4 went dark, Squad Hammer-1 was ordered past the quarantine gate."],
		["BRAVO-ACTUAL · 148.42 MHz", "\"Confirm relay power, sweep the perimeter, report any biological contact. Weapons free if engaged.\""],
		["", ""],
		["SQUAD HAMMER-1 · POST-IMPACT", ""],
		["BRAVO-ACTUAL · 148.42 MHz", "\"Hammer-1, do you copy? If you walked out—grab your sidearm [2], torch [%s], and pack [%s].\"" % [inp.get_action_key_label("toggle_flashlight"), inp.get_action_key_label("toggle_inventory")]],
		["BRAVO-ACTUAL · 148.42 MHz", "\"Power three valley relays to call extraction... You're the last one on net. Good luck.\""],
	]
	if _speaker_lbl != null: _speaker_lbl.text = lines[idx][0]
	if _sub_lbl != null: _sub_lbl.text = lines[idx][1]
	if _audio != null:
		_audio.force_sheltered = (idx == 1 or idx == 3)
		if idx in [1, 4, 5]:
			_audio.play_world_sfx_3d("radio_squelch", _crash_origin, -5.0)
		elif idx == 3:
			_audio.play_voice_tag("gasp", -2.0, 0.90)


func _locate_live_van_nodes() -> void:
	var tree_root := get_tree().get_root()
	if tree_root != null:
		_van_node = tree_root.find_child("WreckedCargoVan", true, false) as Node3D


func _get_van_marker_local_world(mname: String, fallback: Vector3) -> Vector3:
	if _van_node != null and is_instance_valid(_van_node):
		var mk := _van_node.get_node_or_null(mname) as Node3D
		if mk != null: return mk.global_position
	return fallback


func _get_van_exit_pos() -> Vector3:
	return _get_van_marker_local_world("ExitShoulderMarker", _exit_world_pos)


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_lid_top = ColorRect.new()
	_lid_top.anchor_left = 0.0; _lid_top.anchor_right = 1.0
	_lid_top.anchor_top = 0.0; _lid_top.anchor_bottom = 0.0
	_lid_top.color = Color(0.0, 0.0, 0.0, 0.98)
	_lid_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_lid_top)

	_lid_bot = ColorRect.new()
	_lid_bot.anchor_left = 0.0; _lid_bot.anchor_right = 1.0
	_lid_bot.anchor_top = 1.0; _lid_bot.anchor_bottom = 1.0
	_lid_bot.color = Color(0.0, 0.0, 0.0, 0.98)
	_lid_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_lid_bot)

	_bar_top = ColorRect.new()
	_bar_top.anchor_left = 0.0; _bar_top.anchor_right = 1.0
	_bar_top.anchor_top = 0.0; _bar_top.anchor_bottom = 0.115
	_bar_top.color = Color(0.0, 0.0, 0.0, 1.0)
	_bar_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_bar_top)

	_bar_bot = ColorRect.new()
	_bar_bot.anchor_left = 0.0; _bar_bot.anchor_right = 1.0
	_bar_bot.anchor_top = 0.885; _bar_bot.anchor_bottom = 1.0
	_bar_bot.color = Color(0.0, 0.0, 0.0, 1.0)
	_bar_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_bar_bot)

	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_fade_rect)

	var title_wrap := CenterContainer.new()
	title_wrap.anchor_left = 0.1; title_wrap.anchor_right = 0.9
	title_wrap.anchor_top = 0.18; title_wrap.anchor_bottom = 0.36
	title_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(title_wrap)

	_title_box = VBoxContainer.new()
	_title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_title_box.add_theme_constant_override("separation", 4)
	_title_box.visible = false
	title_wrap.add_child(_title_box)

	var main_lbl := Label.new(); main_lbl.text = "DEAD RECKONING"
	main_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(main_lbl, DetourUITheme.FONT_HEADER, 46, Color(0.93, 0.94, 0.92))
	_title_box.add_child(main_lbl)

	var sub_tag := Label.new(); sub_tag.text = "SQUAD HAMMER-1 · SOLE SURVIVOR"
	sub_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(sub_tag, DetourUITheme.FONT_MONO, 12, Color(0.80, 0.42, 0.34))
	_title_box.add_child(sub_tag)

	var sub_wrap := CenterContainer.new()
	sub_wrap.anchor_left = 0.12; sub_wrap.anchor_right = 0.88
	sub_wrap.anchor_top = 0.74; sub_wrap.anchor_bottom = 0.87
	sub_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(sub_wrap)

	_subtitle_box = PanelContainer.new()
	_subtitle_box.custom_minimum_size = Vector2(560, 0)
	_subtitle_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subtitle_box.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.015, 0.018, 0.022, 0.78), Color(0.42, 0.46, 0.48, 0.28), 18, 10))
	sub_wrap.add_child(_subtitle_box)

	var rvb := VBoxContainer.new(); rvb.add_theme_constant_override("separation", 3); _subtitle_box.add_child(rvb)
	_speaker_lbl = Label.new(); _speaker_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(_speaker_lbl, DetourUITheme.FONT_TECH, 11, DetourUITheme.C_FINE_GREEN)
	rvb.add_child(_speaker_lbl)
	_sub_lbl = Label.new(); _sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _sub_lbl.custom_minimum_size = Vector2(600, 0)
	DetourUITheme.style_label(_sub_lbl, DetourUITheme.FONT_MONO, 14, DetourUITheme.C_BONE)
	rvb.add_child(_sub_lbl)

	_skip_lbl = Label.new(); _skip_lbl.text = "[SPACE / ESC] SKIP"
	_skip_lbl.anchor_left = 0.78; _skip_lbl.anchor_right = 0.98
	_skip_lbl.anchor_top = 0.91; _skip_lbl.anchor_bottom = 0.98
	_skip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skip_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(_skip_lbl, DetourUITheme.FONT_TECH, 11, Color(0.62, 0.65, 0.67, 0.75))
	root.add_child(_skip_lbl)
