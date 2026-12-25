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

# Real-time 6-shot animated opening film (~34.5s) built to AA moody rain-noir standards:
# - Wet puddle asphalt shader with animated raindrop ripples & Forward+ SSR reflections
# - Screen-space refracting raindrops/rivulets cleared by synced animated 3D windshield wipers
# - Layered Cascade mountain ridge horizon + double pine walls + ReflectionProbe + moonlight rim
# - Helmeted, goggled, comms-equipped Squad Hammer-1 crew + glowing speedometer/radio cluster
# - Emissive headlamps/taillights + weathered HAMMER-1 side stencils + rear tail-light puddle glow
# - Multi-cut thriller crash: sighting -> over-the-wheel panic yank -> transformer flash + glass shatter
const SHOT_DURS: Array[float] = [5.5, 5.7, 6.0, 6.2, 5.8, 5.3]
const DRIVE_STAGE_Y: float = 340.0
const ROAD_SPEED_MPS: float = 26.0
const LOOP_LEN_M: float = 160.0
const ROAD_TEX_REPEAT_Z: float = 32.0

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

var _drive_stage: Node3D = null
var _drive_van: Node3D = null
var _road_shader_mat: ShaderMaterial = null
var _shoulder_mat: StandardMaterial3D = null
var _drive_props: Array[Node3D] = []
var _drive_being: Node3D = null
var _drive_strobe_a: OmniLight3D = null
var _drive_strobe_b: OmniLight3D = null
var _drive_flash: OmniLight3D = null
var _drive_panic_lt: OmniLight3D = null
var _drive_cam: Camera3D = null
var _drive_dof: CameraAttributesPractical = null
var _drv_miller_skel: Skeleton3D = null
var _drv_pass_holder: Node3D = null
var _drv_wheel_pivot: Node3D = null
var _drv_wiper_l: Node3D = null
var _drv_wiper_r: Node3D = null
var _drive_rain: GPUParticles3D = null
var _road_scroll_v: float = 0.0

var _wreck_fx_root: Node3D = null
var _wreck_rain: GPUParticles3D = null

var _sfx_crash_player: AudioStreamPlayer = null
var _sfx_tinnitus_player: AudioStreamPlayer = null

var _shot_idx: int = 0
var _shot_t: float = 0.0
var _orig_fov: float = 68.0
var _screech_sfx_fired: bool = false
var _tinnitus_sfx_fired: bool = false
var _storm_swelled: bool = false
var _drive_z_accum: float = 0.0

var _fade_rect: ColorRect
var _flash_rect: ColorRect
var _screen_fx_mat: ShaderMaterial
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
	_build_crash_audio()

	if skip_immediate or (_delta_store != null and _delta_store.cold_open_completed):
		force_complete_immediately()
		return

	_locate_live_van_nodes()
	_build_driving_stage()
	_build_wreck_fx()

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
	if _wreck_rain != null and is_instance_valid(_wreck_rain):
		_wreck_rain.emitting = false
	if _sfx_crash_player != null:
		_sfx_crash_player.stop()
	if _sfx_tinnitus_player != null:
		_sfx_tinnitus_player.stop()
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


func _build_crash_audio() -> void:
	_sfx_crash_player = AudioStreamPlayer.new()
	var s1 := ResourceLoader.load("res://assets/audio/sfx/crash/tire_screech_crash.wav")
	if s1 is AudioStream:
		_sfx_crash_player.stream = s1 as AudioStream
		_sfx_crash_player.volume_db = 2.0
	add_child(_sfx_crash_player)

	_sfx_tinnitus_player = AudioStreamPlayer.new()
	var s2 := ResourceLoader.load("res://assets/audio/sfx/crash/tinnitus_ring.wav")
	if s2 is AudioStream:
		_sfx_tinnitus_player.stream = s2 as AudioStream
		_sfx_tinnitus_player.volume_db = -4.0
	add_child(_sfx_tinnitus_player)


func _build_driving_stage() -> void:
	var pw := get_parent()
	if pw == null:
		return
	_drive_stage = Node3D.new()
	_drive_stage.name = "CutsceneDrivingStage"
	_drive_stage.position = Vector3(0.0, DRIVE_STAGE_Y, 0.0)
	pw.add_child(_drive_stage)

	# Cool slate moonlight rim/fill carving the wet OD-green truck panels & pine ridges out of darkness
	var moon_rim := DirectionalLight3D.new()
	moon_rim.rotation_degrees = Vector3(-28.0, -135.0, 0.0)
	moon_rim.light_color = Color(0.54, 0.68, 0.88)
	moon_rim.light_energy = 0.72
	moon_rim.shadow_enabled = false
	_drive_stage.add_child(moon_rim)

	# Custom wet-puddle asphalt shader with animated raindrop ripples & SSR reflections
	var road_sh := ResourceLoader.load("res://shaders/wet_asphalt_puddle.gdshader") as Shader
	_road_shader_mat = ShaderMaterial.new()
	_road_shader_mat.shader = road_sh
	_road_shader_mat.set_shader_parameter("albedo_tex", ResourceLoader.load("res://assets/textures/asphalt_02/asphalt_02_Diffuse.png"))
	_road_shader_mat.set_shader_parameter("normal_tex", ResourceLoader.load("res://assets/textures/asphalt_02/asphalt_02_nor_gl.png"))
	_road_shader_mat.set_shader_parameter("rough_tex", ResourceLoader.load("res://assets/textures/asphalt_02/asphalt_02_Rough.png"))
	_road_shader_mat.set_shader_parameter("ao_tex", ResourceLoader.load("res://assets/textures/asphalt_02/asphalt_02_AO.png"))
	_road_shader_mat.set_shader_parameter("uv_scale", Vector2(2.4, ROAD_TEX_REPEAT_Z))
	_road_shader_mat.set_shader_parameter("puddle_level", 0.50)

	var road := MeshInstance3D.new()
	var rplane := PlaneMesh.new()
	rplane.size = Vector2(11.4, LOOP_LEN_M)
	rplane.subdivide_width = 16
	rplane.subdivide_depth = 48
	road.mesh = rplane
	road.position = Vector3.ZERO
	road.material_override = _road_shader_mat
	_drive_stage.add_child(road)

	# 2K Poly Haven wet forest-floor shoulders catching headlight grazing light
	_shoulder_mat = StandardMaterial3D.new()
	var f_diff := ResourceLoader.load("res://assets/textures/forest_ground_04/forest_ground_04_Diffuse.png") as Texture2D
	var f_norm := ResourceLoader.load("res://assets/textures/forest_ground_04/forest_ground_04_nor_gl.png") as Texture2D
	var f_rough := ResourceLoader.load("res://assets/textures/forest_ground_04/forest_ground_04_Rough.png") as Texture2D
	_shoulder_mat.albedo_color = Color(0.40, 0.39, 0.36)
	_shoulder_mat.albedo_texture = f_diff
	if f_norm != null:
		_shoulder_mat.normal_enabled = true
		_shoulder_mat.normal_texture = f_norm
		_shoulder_mat.normal_scale = 1.4
	_shoulder_mat.roughness = 0.58
	if f_rough != null:
		_shoulder_mat.roughness_texture = f_rough
	_shoulder_mat.clearcoat_enabled = true
	_shoulder_mat.clearcoat = 0.42
	_shoulder_mat.clearcoat_roughness = 0.20
	_shoulder_mat.uv1_scale = Vector3(3.4, ROAD_TEX_REPEAT_Z * 0.9, 1.0)
	for sx in [-15.5, 15.5]:
		var sh := MeshInstance3D.new()
		var sp := PlaneMesh.new(); sp.size = Vector2(20.0, LOOP_LEN_M)
		sh.mesh = sp; sh.position = Vector3(sx, -0.04, 0.0); sh.material_override = _shoulder_mat
		_drive_stage.add_child(sh)

	# Layered dark Cascade mountain ridge silhouette ring (eliminates flat empty sunset void!)
	_build_mountain_horizon_ring()

	# Dashed yellow centerline, reflective amber cat-eye markers, guardrails & DOUBLE layered pine wall
	var line_mat := StandardMaterial3D.new()
	line_mat.albedo_color = Color(0.78, 0.60, 0.14)
	line_mat.roughness = 0.28
	line_mat.clearcoat_enabled = true
	line_mat.clearcoat = 0.85
	var reflector_mat := StandardMaterial3D.new()
	reflector_mat.albedo_color = Color(1.0, 0.66, 0.14)
	reflector_mat.emission_enabled = true
	reflector_mat.emission = Color(1.0, 0.58, 0.10)
	reflector_mat.emission_energy_multiplier = 3.2
	var guard_mat := StandardMaterial3D.new()
	guard_mat.albedo_color = Color(0.32, 0.34, 0.36)
	guard_mat.roughness = 0.32
	guard_mat.metallic = 0.72
	guard_mat.clearcoat_enabled = true
	guard_mat.clearcoat = 0.62

	var pine_mesh: Mesh = null
	var pine_ps := ResourceLoader.load("res://assets/models/trees_hd/baked/pnw_fir_01.res")
	if pine_ps is Mesh:
		pine_mesh = pine_ps as Mesh
	for i in range(22):
		var zp := -LOOP_LEN_M * 0.5 + float(i) * (LOOP_LEN_M / 22.0)
		var prop_row := Node3D.new()
		prop_row.position = Vector3(0.0, 0.0, zp)
		_drive_stage.add_child(prop_row)
		var stripe := MeshInstance3D.new()
		var sm := BoxMesh.new(); sm.size = Vector3(0.16, 0.02, 3.2)
		stripe.mesh = sm; stripe.position = Vector3(0.0, 0.015, 0.0); stripe.material_override = line_mat
		prop_row.add_child(stripe)
		var stud := MeshInstance3D.new()
		var stm := BoxMesh.new(); stm.size = Vector3(0.12, 0.035, 0.12)
		stud.mesh = stm; stud.position = Vector3(0.0, 0.022, 1.8); stud.material_override = reflector_mat
		prop_row.add_child(stud)
		for side in [-1.0, 1.0]:
			var post := MeshInstance3D.new()
			var pm := BoxMesh.new(); pm.size = Vector3(0.16, 0.85, 0.16)
			post.mesh = pm; post.position = Vector3(side * 5.2, 0.42, 0.0); post.material_override = guard_mat
			prop_row.add_child(post)
			var refl := MeshInstance3D.new()
			var rfm := BoxMesh.new(); rfm.size = Vector3(0.06, 0.12, 0.06)
			refl.mesh = rfm; refl.position = Vector3(side * 5.04, 0.64, 0.0); refl.material_override = reflector_mat
			prop_row.add_child(refl)
			var rail := MeshInstance3D.new()
			var rm := BoxMesh.new(); rm.size = Vector3(0.08, 0.28, LOOP_LEN_M / 22.0 + 0.15)
			rail.mesh = rm; rail.position = Vector3(side * 5.1, 0.62, 0.0); rail.material_override = guard_mat
			prop_row.add_child(rail)
			# Double-depth dense pine wall (keep +X camera-side corridor clear for Shot 0 hero tracking!)
			var lateral_base: float = 14.5 if side > 0.0 else 6.8
			for layer_idx in range(2):
				var tr_n: Node3D
				if pine_mesh != null:
					var mi := MeshInstance3D.new(); mi.mesh = pine_mesh
					mi.scale = Vector3.ONE * (1.05 + float((i + layer_idx * 3) % 4) * 0.24)
					tr_n = mi
				else:
					var mi := MeshInstance3D.new(); var cm := CylinderMesh.new()
					cm.top_radius = 0.0; cm.bottom_radius = 2.6; cm.height = 14.0
					mi.mesh = cm; mi.position.y = 7.0; tr_n = mi
				tr_n.position = Vector3(side * (lateral_base + float(layer_idx) * 6.5 + float((i * 7 + layer_idx * 3) % 4)), 0.0, float(((i + layer_idx) % 3) - 1) * 1.8)
				tr_n.rotation.y = float(i * 2 + layer_idx) * 1.3
				prop_row.add_child(tr_n)
		_drive_props.append(prop_row)

	# Full rain-soaked OD-green military transport moving forward along -Z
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
		_setup_driving_steering_pivot(vi)
		_setup_driving_wiper_pivots(vi)

	# Real ReflectionProbe on the truck so wet clearcoat steel panels reflect sky, strobe & pines!
	var rp := ReflectionProbe.new()
	rp.update_mode = ReflectionProbe.UPDATE_ONCE
	rp.box_projection = true
	rp.size = Vector3(28.0, 12.0, 36.0)
	rp.position = Vector3(0.0, 2.5, -2.0)
	rp.intensity = 1.35
	_drive_van.add_child(rp)

	# Seats facing -Z (yaw = 0.0): Miller wears PASGT helmet + visor + gaiter + headset!
	var dummy_squad := [
		{"id": "drv_m", "outfit": "squad", "pose": "seated_drive", "tag": "Driver", "pickup_id": "cs_d", "loot": "medkit", "obs": ""},
		{"id": "drv_p", "outfit": "squad", "pose": "seated_passenger", "tag": "Passenger", "pickup_id": "cs_p", "loot": "medkit", "obs": ""},
	]
	PosedBodyBuilder.spawn_posed_body_vignette(_drive_van, Vector3(-0.47, 0.34, -1.26), 0.0, dummy_squad[0], 90)
	var m_holder := _drive_van.get_node_or_null("FallenBody_drv_m_90")
	if m_holder != null:
		var sks := m_holder.find_children("*", "Skeleton3D", true, false)
		if not sks.is_empty():
			_drv_miller_skel = sks[0] as Skeleton3D
		for ch in m_holder.find_children("*", "CollisionShape3D", true, false):
			ch.queue_free()

	_drv_pass_holder = Node3D.new()
	_drv_pass_holder.name = "DrivePassengerDummy"
	_drive_van.add_child(_drv_pass_holder)
	PosedBodyBuilder.spawn_posed_body_vignette(_drv_pass_holder, Vector3(0.47, 0.36, -1.26), 0.0, dummy_squad[1], 91)

	# High-beam headlights cutting volumetric mist + rear glowing red tail-light puddle pools!
	for hx in [-0.78, 0.78]:
		var sp := SpotLight3D.new()
		sp.position = Vector3(hx, 0.94, -2.98)
		sp.rotation_degrees = Vector3(-2.5, 0.0, 0.0)
		sp.light_color = Color(1.0, 0.94, 0.80)
		sp.light_energy = 26.0
		sp.light_volumetric_fog_energy = 9.0
		sp.spot_range = 78.0
		sp.spot_angle = 38.0
		sp.shadow_enabled = true
		_drive_van.add_child(sp)
	for tx in [-0.86, 0.86]:
		var tail_lt := OmniLight3D.new()
		tail_lt.position = Vector3(tx, 1.05, 3.25)
		tail_lt.light_color = Color(1.0, 0.10, 0.06)
		tail_lt.light_energy = 4.2
		tail_lt.light_volumetric_fog_energy = 2.8
		tail_lt.omni_range = 10.5
		_drive_van.add_child(tail_lt)

	# Subtle emerald instrument-cluster glow rising from behind the steering wheel!
	var dash_lt := OmniLight3D.new()
	dash_lt.position = Vector3(-0.46, 1.24, -1.66)
	dash_lt.light_color = Color(0.24, 0.88, 0.56)
	dash_lt.light_energy = 0.78
	dash_lt.omni_range = 2.6
	_drive_van.add_child(dash_lt)

	_drive_panic_lt = OmniLight3D.new()
	_drive_panic_lt.position = Vector3(-0.46, 1.48, -1.85)
	_drive_panic_lt.light_color = Color(0.95, 0.84, 0.68)
	_drive_panic_lt.light_energy = 0.0
	_drive_panic_lt.omni_range = 3.2
	_drive_van.add_child(_drive_panic_lt)

	_drive_strobe_a = OmniLight3D.new()
	_drive_strobe_a.position = Vector3(-0.48, 2.95, -0.95)
	_drive_strobe_a.light_color = Color(1.0, 0.48, 0.08); _drive_strobe_a.light_energy = 5.2
	_drive_strobe_a.light_volumetric_fog_energy = 4.0; _drive_strobe_a.omni_range = 22.0
	_drive_van.add_child(_drive_strobe_a)

	_drive_strobe_b = OmniLight3D.new()
	_drive_strobe_b.position = Vector3(0.48, 2.95, -0.95)
	_drive_strobe_b.light_color = Color(1.0, 0.10, 0.08); _drive_strobe_b.light_energy = 4.5
	_drive_strobe_b.light_volumetric_fog_energy = 3.4; _drive_strobe_b.omni_range = 20.0
	_drive_van.add_child(_drive_strobe_b)

	_drive_flash = OmniLight3D.new()
	_drive_flash.position = Vector3(0.0, 2.0, -5.2)
	_drive_flash.light_color = Color(0.62, 0.86, 1.0); _drive_flash.light_energy = 0.0; _drive_flash.omni_range = 38.0
	_drive_stage.add_child(_drive_flash)

	# Keep Woodland Being's REAL 2K PBR wet charred bark textures
	var bps := ResourceLoader.load("res://assets/models/entities/woodland_being_hd.glb") as PackedScene
	if bps != null:
		_drive_being = bps.instantiate() as Node3D
		_drive_being.scale = Vector3(1.05, 1.22, 1.05)
		_drive_being.position = Vector3(-2.6, 0.0, -48.0)
		_drive_being.visible = false
		for mi in _drive_being.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if m.mesh == null: continue
			for s in range(m.mesh.get_surface_count()):
				var orig := m.get_active_material(s)
				if orig is StandardMaterial3D:
					var dup := (orig as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.roughness = 0.54
					dup.clearcoat_enabled = true
					dup.clearcoat = 0.52
					dup.clearcoat_roughness = 0.18
					dup.rim_enabled = true
					dup.rim = 0.42
					m.set_surface_override_material(s, dup)
		_drive_stage.add_child(_drive_being)

	# Camera with subtle physical DOF for intimate cinematic focus separation
	_drive_dof = CameraAttributesPractical.new()
	_drive_dof.dof_blur_far_enabled = false
	_drive_dof.dof_blur_near_enabled = false
	_drive_dof.dof_blur_amount = 0.08
	_drive_cam = Camera3D.new()
	_drive_cam.attributes = _drive_dof
	_drive_cam.fov = 44.0
	_drive_cam.near = 0.08
	_drive_cam.far = 280.0
	_drive_stage.add_child(_drive_cam)
	_drive_cam.current = true

	_drive_rain = _make_rain_particles(950, Vector3(18.0, 9.0, 26.0), Vector3(-1.4, -22.0, 14.0))
	_drive_rain.position = Vector3(0.0, 3.0, -14.0)
	_drive_cam.add_child(_drive_rain)


func _build_mountain_horizon_ring() -> void:
	var mtn_mat := StandardMaterial3D.new()
	mtn_mat.albedo_color = Color(0.035, 0.048, 0.062)
	mtn_mat.roughness = 0.96
	mtn_mat.metallic = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 98412
	for i in range(18):
		var ang := TAU * float(i) / 18.0
		var dist := rng.randf_range(95.0, 130.0)
		var peak := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = rng.randf_range(2.0, 10.0)
		pm.bottom_radius = rng.randf_range(26.0, 48.0)
		pm.height = rng.randf_range(28.0, 62.0)
		pm.radial_segments = 7
		peak.mesh = pm
		peak.position = Vector3(cos(ang) * dist, pm.height * 0.36 - 4.0, sin(ang) * dist)
		peak.rotation.y = rng.randf_range(0.0, TAU)
		peak.material_override = mtn_mat
		_drive_stage.add_child(peak)


func _setup_driving_steering_pivot(van_inst: Node3D) -> void:
	var pivot := Node3D.new()
	pivot.name = "SteeringWheelPivot"
	pivot.position = Vector3(-1.645, 1.21, 0.46)
	van_inst.add_child(pivot)
	var wheel_names := ["Cab steering wheel rim", "Cab steering wheel boss", "Cab steering spoke", "Cab steering spoke_001", "Cab steering spoke_002"]
	var found: Array[Node3D] = []
	for wn in wheel_names:
		var node := van_inst.find_child(wn, true, false) as Node3D
		if node != null: found.append(node)
	if found.is_empty():
		pivot.queue_free(); return
	for wn_node in found:
		var xf := wn_node.transform
		var p := wn_node.get_parent()
		while p != null and p != van_inst:
			if p is Node3D: xf = (p as Node3D).transform * xf
			p = p.get_parent()
		wn_node.owner = null
		wn_node.get_parent().remove_child(wn_node)
		pivot.add_child(wn_node)
		wn_node.transform = Transform3D(Basis.IDENTITY, -pivot.position) * xf
	_drv_wheel_pivot = pivot


func _setup_driving_wiper_pivots(van_inst: Node3D) -> void:
	var specs := [
		{"name": "WiperPivot_L", "pos": Vector3(-2.200, 1.234, 0.621), "parts": ["Wiper arm", "Wiper rubber blade"]},
		{"name": "WiperPivot_R", "pos": Vector3(-2.219, 1.234, -0.050), "parts": ["Wiper arm_001", "Wiper rubber blade_001"]},
	]
	for spec in specs:
		var pv := Node3D.new()
		pv.name = String(spec["name"])
		pv.position = spec["pos"] as Vector3
		van_inst.add_child(pv)
		var plist: Array = spec["parts"] as Array
		var found: Array[Node3D] = []
		for pn in plist:
			var nd := van_inst.find_child(String(pn), true, false) as Node3D
			if nd != null: found.append(nd)
		if found.is_empty():
			pv.queue_free(); continue
		for wn_node in found:
			var xf := wn_node.transform
			var p := wn_node.get_parent()
			while p != null and p != van_inst:
				if p is Node3D: xf = (p as Node3D).transform * xf
				p = p.get_parent()
			wn_node.owner = null
			wn_node.get_parent().remove_child(wn_node)
			pv.add_child(wn_node)
			wn_node.transform = Transform3D(Basis.IDENTITY, -pv.position) * xf
		if String(spec["name"]) == "WiperPivot_L": _drv_wiper_l = pv
		else: _drv_wiper_r = pv


func _build_wreck_fx() -> void:
	if _van_node == null or not is_instance_valid(_van_node):
		return
	_wreck_fx_root = Node3D.new()
	_wreck_fx_root.name = "CutsceneWreckFX"
	_van_node.add_child(_wreck_fx_root)

	_wreck_rain = _make_rain_particles(900, Vector3(16.0, 10.0, 16.0), Vector3(-1.2, -16.0, 2.2))
	_wreck_rain.position = Vector3(0.0, 4.5, 0.0)
	_wreck_fx_root.add_child(_wreck_rain)

	# Rising soft wispy steam plume from the crushed radiator hood
	var steam := GPUParticles3D.new()
	steam.amount = 52
	steam.lifetime = 3.2
	steam.position = Vector3(-2.65, 1.02, 0.08)
	var spm := ParticleProcessMaterial.new()
	spm.direction = Vector3(0.08, 1.0, 0.12)
	spm.spread = 24.0
	spm.initial_velocity_min = 0.45
	spm.initial_velocity_max = 1.15
	spm.gravity = Vector3(-0.28, 0.35, 0.20)
	spm.scale_min = 0.50
	spm.scale_max = 1.35
	var s_fade := Gradient.new()
	s_fade.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.42), Color(1, 1, 1, 0.18), Color(1, 1, 1, 0.0)])
	s_fade.offsets = PackedFloat32Array([0.0, 0.18, 0.58, 1.0])
	var s_ramp := GradientTexture1D.new(); s_ramp.gradient = s_fade
	spm.color_ramp = s_ramp
	steam.process_material = spm
	var s_quad := QuadMesh.new(); s_quad.size = Vector2(1.05, 1.05)
	var s_grad := Gradient.new()
	s_grad.colors = PackedColorArray([Color(0.84, 0.86, 0.90, 0.34), Color(0.76, 0.78, 0.84, 0.14), Color(0.72, 0.74, 0.80, 0.0)])
	s_grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var s_rad := GradientTexture2D.new()
	s_rad.width = 128; s_rad.height = 128
	s_rad.fill = GradientTexture2D.FILL_RADIAL
	s_rad.fill_from = Vector2(0.5, 0.5); s_rad.fill_to = Vector2(0.5, 0.0)
	s_rad.gradient = s_grad
	var s_mat := StandardMaterial3D.new()
	s_mat.albedo_texture = s_rad
	s_mat.albedo_color = Color(0.82, 0.84, 0.88, 1.0)
	s_mat.vertex_color_use_as_albedo = true
	s_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	s_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	s_quad.material = s_mat
	steam.draw_pass_1 = s_quad
	_wreck_fx_root.add_child(steam)

	# Crisp fine blue-white electric sparks spraying off the downed power line on the hood
	var sparks := GPUParticles3D.new()
	sparks.amount = 30
	sparks.lifetime = 0.55
	sparks.position = Vector3(-2.45, 1.00, 0.16)
	var spk_pm := ParticleProcessMaterial.new()
	spk_pm.direction = Vector3(0.2, 1.0, 0.0)
	spk_pm.spread = 68.0
	spk_pm.initial_velocity_min = 2.2
	spk_pm.initial_velocity_max = 5.8
	spk_pm.gravity = Vector3(0.0, -9.8, 0.0)
	sparks.process_material = spk_pm
	var spk_q := QuadMesh.new(); spk_q.size = Vector2(0.012, 0.12)
	var spk_g := Gradient.new()
	spk_g.colors = PackedColorArray([Color(1.0, 0.98, 0.90, 0.0), Color(0.86, 0.95, 1.0, 1.0), Color(0.55, 0.82, 1.0, 0.0)])
	spk_g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var spk_tex := GradientTexture2D.new()
	spk_tex.width = 8; spk_tex.height = 32
	spk_tex.fill_from = Vector2(0.5, 0.0); spk_tex.fill_to = Vector2(0.5, 1.0)
	spk_tex.gradient = spk_g
	var spk_m := StandardMaterial3D.new()
	spk_m.albedo_texture = spk_tex
	spk_m.albedo_color = Color(0.82, 0.94, 1.0, 1.0)
	spk_m.emission_enabled = true
	spk_m.emission = Color(0.72, 0.90, 1.0)
	spk_m.emission_energy_multiplier = 4.5
	spk_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spk_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spk_m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	spk_q.material = spk_m
	sparks.draw_pass_1 = spk_q
	_wreck_fx_root.add_child(sparks)


static func _make_rain_particles(cnt: int, extents: Vector3, vel: Vector3) -> GPUParticles3D:
	var gp := GPUParticles3D.new()
	gp.amount = cnt
	gp.lifetime = 0.85
	gp.preprocess = 0.5
	gp.visibility_aabb = AABB(-extents * 1.5, extents * 3.0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents * 0.5
	pm.direction = vel.normalized()
	pm.spread = 4.0
	pm.initial_velocity_min = vel.length() * 0.85
	pm.initial_velocity_max = vel.length() * 1.15
	pm.gravity = Vector3.ZERO
	gp.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.008, 0.42)
	var r_grad := Gradient.new()
	r_grad.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(0.82, 0.90, 1.0, 0.52), Color(1, 1, 1, 0.0)])
	r_grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var r_tex := GradientTexture2D.new()
	r_tex.width = 8; r_tex.height = 64
	r_tex.fill_from = Vector2(0.5, 0.0); r_tex.fill_to = Vector2(0.5, 1.0)
	r_tex.gradient = r_grad
	var m := StandardMaterial3D.new()
	m.albedo_texture = r_tex
	m.albedo_color = Color(0.78, 0.86, 0.96, 0.36)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 2.8
	m.distance_fade_max_distance = 5.2
	qm.material = m
	gp.draw_pass_1 = qm
	return gp


func _destroy_driving_stage() -> void:
	if _drive_stage != null and is_instance_valid(_drive_stage):
		_drive_stage.queue_free()
	_drive_stage = null
	_drive_van = null
	_drive_cam = null
	_drive_dof = null
	_drv_miller_skel = null
	_drv_pass_holder = null
	_drv_wheel_pivot = null
	_drv_wiper_l = null
	_drv_wiper_r = null
	_drive_rain = null
	_road_shader_mat = null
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

	var impact_aberration: float = 0.0
	var glass_rain_amt: float = 0.0
	var glass_crack_amt: float = 0.0
	var wiper_phase: float = 0.5 + 0.5 * sin(escape_timer_sec * 4.2)
	if _flash_rect != null:
		_flash_rect.color.a = lerpf(_flash_rect.color.a, 0.0, minf(1.0, delta * 12.0))

	if _shot_idx <= 2 and _drive_stage != null:
		var spd: float = ROAD_SPEED_MPS
		var steer_norm: float = sin(escape_timer_sec * 1.15) * 0.14
		var panic_norm: float = 0.0
		var look_yaw: float = sin(escape_timer_sec * 0.7) * 5.0
		if _shot_idx == 2:
			if raw_u > 0.36 and raw_u <= 0.56:
				var pu := clampf((raw_u - 0.36) / 0.16, 0.0, 1.0)
				panic_norm = pu
				steer_norm = lerpf(0.05, -0.95, pu * pu)
				look_yaw = lerpf(4.0, -3.0, pu)
			elif raw_u > 0.56:
				panic_norm = 1.0
				steer_norm = -1.0
				spd = ROAD_SPEED_MPS * clampf(1.0 - (raw_u - 0.56) / 0.22, 0.12, 1.0)

		_drive_z_accum += spd * delta
		var uv_step: float = spd * delta * (ROAD_TEX_REPEAT_Z / LOOP_LEN_M)
		_road_scroll_v -= uv_step
		if _road_shader_mat != null:
			_road_shader_mat.set_shader_parameter("scroll_v", _road_scroll_v)
			_road_shader_mat.set_shader_parameter("time_sec", escape_timer_sec)
		if _shoulder_mat != null:
			_shoulder_mat.uv1_offset.y -= uv_step * 0.9

		for pr in _drive_props:
			pr.position.z += spd * delta
			if pr.position.z > LOOP_LEN_M * 0.5:
				pr.position.z -= LOOP_LEN_M

		if _drv_miller_skel != null:
			SkeletonPoseController.update_driving_rig(_drv_miller_skel, escape_timer_sec, steer_norm, look_yaw, panic_norm)
		if _drv_wheel_pivot != null:
			_drv_wheel_pivot.rotation.x = steer_norm * 0.65
		# Rhythmic animated 3D wiper blades clearing the wet windshield!
		var w_ang := (wiper_phase - 0.5) * 1.45
		if _drv_wiper_l != null: _drv_wiper_l.rotation.z = w_ang
		if _drv_wiper_r != null: _drv_wiper_r.rotation.z = w_ang

		if _drive_van != null:
			var road_vib := sin(_drive_z_accum * 0.85) * 0.026 + sin(_drive_z_accum * 2.3) * 0.010
			var brake_pitch := -0.058 * clampf((raw_u - 0.54) / 0.12, 0.0, 1.0) if _shot_idx == 2 else 0.0
			_drive_van.position.y = road_vib
			if _shot_idx < 2:
				_drive_van.rotation = Vector3(sin(_drive_z_accum * 0.5) * 0.008, 0.0, steer_norm * -0.04 + sin(_drive_z_accum * 0.42) * 0.010)
			else:
				_drive_van.rotation.x = brake_pitch

		if _drive_strobe_a != null and _drive_strobe_b != null:
			var st_pulse := sin(escape_timer_sec * 8.4)
			_drive_strobe_a.light_energy = 5.4 if st_pulse > 0.0 else 0.35
			_drive_strobe_b.light_energy = 4.8 if st_pulse <= 0.0 else 0.35

		if _shot_idx == 0:
			# Low dramatic 3/4 rear-side wet-puddle chase: red taillights + HAMMER-1 stencil + SSR reflections!
			if _drive_dof != null:
				_drive_dof.dof_blur_near_enabled = false
				_drive_dof.dof_blur_far_enabled = true
				_drive_dof.dof_blur_far_distance = 42.0
				_drive_dof.dof_blur_far_transition = 28.0
			_drive_cam.fov = lerpf(44.0, 40.0, u)
			_drive_cam.global_position = _drive_stage.global_position + Vector3(lerpf(7.8, 7.2, u), lerpf(1.05, 1.75, u), lerpf(9.2, 2.2, u))
			_drive_cam.look_at(_drive_van.global_position + Vector3(-0.2, 1.25, -0.4), Vector3.UP)
			_drive_cam.rotation.z = 0.0
			_fade_rect.color.a = clampf(1.0 - (_shot_t / 0.9), 0.0, 1.0)
		elif _shot_idx == 1:
			# Moody over-shoulder cab view past helmeted Miller & glowing cluster through rain-streaked glass!
			if _drv_pass_holder != null: _drv_pass_holder.visible = false
			if _drive_dof != null:
				_drive_dof.dof_blur_far_enabled = false
				_drive_dof.dof_blur_near_enabled = true
				_drive_dof.dof_blur_near_distance = 0.48
				_drive_dof.dof_blur_near_transition = 0.28
			_drive_cam.fov = 62.0
			_drive_cam.global_position = _drive_van.global_position + Vector3(0.42, 1.48, -1.24)
			var miller_look := Vector3(-0.47, 1.34, -1.42)
			var road_look := Vector3(-0.10, 1.28, -14.0)
			var pan_t := clampf((u - 0.16) / 0.66, 0.0, 1.0)
			var pan_s := pan_t * pan_t * (3.0 - 2.0 * pan_t)
			_drive_cam.look_at(_drive_van.global_position + miller_look.lerp(road_look, pan_s), Vector3.UP)
			_drive_cam.rotation.z = 0.0
			glass_rain_amt = clampf(pan_s * 1.15, 0.18, 0.85)
			_fade_rect.color.a = 0.0
		elif _shot_idx == 2:
			if _drv_pass_holder != null: _drv_pass_holder.visible = true
			if _drive_being != null:
				_drive_being.visible = true
				var bx := lerpf(-3.2, 0.9, clampf(raw_u * 2.2, 0.0, 1.0))
				var bz := lerpf(-44.0, -7.5, clampf(raw_u * 1.45, 0.0, 1.0))
				_drive_being.position = Vector3(bx, 0.0, bz)
				_drive_being.rotation = Vector3(0.08 + sin(escape_timer_sec * 9.0) * 0.05, 0.12, sin(escape_timer_sec * 7.0) * 0.09)

			if raw_u < 0.36:
				# Cut A: Rain-refracting low windshield POV spotting wet 2K PBR entity in high beams
				if _drive_panic_lt != null: _drive_panic_lt.light_energy = 0.0
				_drive_cam.fov = lerpf(56.0, 48.0, raw_u / 0.36)
				_drive_cam.global_position = _drive_van.global_position + Vector3(0.0, 1.42, -2.08)
				_drive_cam.look_at(_drive_van.global_position + Vector3(lerpf(-0.6, -0.1, raw_u / 0.36), 1.30, -16.0), Vector3.UP)
				_drive_cam.rotation.z = 0.0
				glass_rain_amt = 0.62
				_fade_rect.color.a = 0.0
			elif raw_u < 0.56:
				# Cut B: Tight over-the-wheel action shot — helmeted Miller yanking the wheel left!
				if not _screech_sfx_fired:
					_screech_sfx_fired = true
					if _sfx_crash_player != null and _sfx_crash_player.stream != null:
						_sfx_crash_player.play()
				var cu := (raw_u - 0.36) / 0.20
				if _drive_panic_lt != null: _drive_panic_lt.light_energy = lerpf(0.30, 0.85, cu)
				_drive_cam.fov = lerpf(50.0, 42.0, cu)
				var jitter := Vector3(sin(escape_timer_sec * 52.0), cos(escape_timer_sec * 47.0), 0.0) * 0.025 * cu
				_drive_cam.global_position = _drive_van.global_position + Vector3(0.28, 1.42, -1.62) + jitter
				_drive_cam.look_at(_drive_van.global_position + Vector3(-0.48, 1.30, -1.48), Vector3.UP)
				_drive_cam.rotation.z = -0.09 * cu
				_fade_rect.color.a = 0.0
			else:
				# Cut C: Braking nose-dive, wild swerve, transformer flash & refractive glass shatter!
				if _drive_panic_lt != null: _drive_panic_lt.light_energy = 0.0
				var iu := clampf((raw_u - 0.56) / 0.18, 0.0, 1.0)
				if _drive_van != null:
					_drive_van.position.x = 1.6 - iu * 3.1
					_drive_van.rotation.y = iu * 0.48
					_drive_van.rotation.z = iu * 0.34
				var shake := Vector3(sin(escape_timer_sec * 64.0), cos(escape_timer_sec * 71.0), 0.0) * (0.09 + 0.14 * iu)
				_drive_cam.fov = lerpf(58.0, 74.0, iu)
				_drive_cam.global_position = _drive_van.global_position + Vector3(-0.08, 1.46, -2.06) + shake
				_drive_cam.look_at(_drive_van.global_position + Vector3(-0.2 + iu * 0.6, 1.24 - iu * 0.35, -14.0), Vector3.UP)
				_drive_cam.rotation.z = iu * 0.42
				glass_rain_amt = 0.45
				if raw_u >= 0.65 and raw_u < 0.74:
					if _drive_flash != null: _drive_flash.light_energy = 32.0
					if _flash_rect != null: _flash_rect.color = Color(0.76, 0.90, 1.0, 0.56)
					glass_crack_amt = 1.0
					impact_aberration = 0.018
				if raw_u >= 0.72 and not _tinnitus_sfx_fired:
					_tinnitus_sfx_fired = true
					if _sfx_tinnitus_player != null and _sfx_tinnitus_player.stream != null:
						_sfx_tinnitus_player.play()
				_fade_rect.color.a = 1.0 if raw_u > 0.74 else 0.0
	else:
		if _drive_stage != null:
			_destroy_driving_stage()
		if _wreck_rain != null and is_instance_valid(_wreck_rain):
			_wreck_rain.visible = (_shot_idx != 4)
		if _player != null and _player.camera_pivot != null:
			if _shot_idx == 3:
				_fade_rect.color.a = clampf(1.0 - (_shot_t / 1.4), 0.0, 1.0)
				var blink := sin(clampf(_shot_t / 2.2, 0.0, 1.0) * PI * 2.0) * 0.14 if _shot_t < 2.2 else 0.0
				var open_lid := clampf((_shot_t - 0.5) / 2.0, 0.0, 1.0)
				var lid_h := clampf(0.46 * (1.0 - open_lid) + maxf(0.0, blink), 0.0, 0.50)
				_lid_top.anchor_bottom = lid_h
				_lid_bot.anchor_top = 1.0 - lid_h
				impact_aberration = 0.006 * maxf(0.0, 1.0 - _shot_t / 2.4)
				var cab_p := _get_van_marker_local_world("DriverEyeMarker", _crash_origin + Vector3(0.0, 1.45, 0.0))
				var miller_p := _van_node.to_global(Vector3(-1.42, 1.24, 0.44)) if _van_node != null else _crash_origin
				var windshield_p := _van_node.to_global(Vector3(-4.2, 1.24, 0.12)) if _van_node != null else _crash_origin + Vector3.FORWARD * 4.0
				_player.camera_pivot.global_position = cab_p
				var look_target := windshield_p.lerp(miller_p, clampf(u * 1.45, 0.0, 1.0))
				_player.camera_pivot.look_at(look_target, Vector3.UP)
				if _player.camera != null: _player.camera.fov = 52.0
			elif _shot_idx == 4:
				_lid_top.anchor_bottom = 0.0; _lid_bot.anchor_top = 1.0
				if not _storm_swelled:
					_storm_swelled = true
					if _audio != null:
						_audio.force_sheltered = false
						_audio.play_world_sfx_3d("van_door_open", _crash_origin, 3.0)
				var p0 := _van_node.to_global(Vector3(-0.2, 1.42, 0.0)) if _van_node != null else _crash_origin + Vector3(0.0, 1.4, 0.0)
				var p1 := _van_node.to_global(Vector3(4.9, 1.52, -0.35)) if _van_node != null else _crash_origin + Vector3(0.0, 1.5, 4.5)
				var lk := _van_node.to_global(Vector3(1.85, 0.92, 0.05)) if _van_node != null else _crash_origin
				_player.camera_pivot.global_position = p0.lerp(p1, u)
				_player.camera_pivot.look_at(lk, Vector3.UP)
				if _player.camera != null: _player.camera.fov = 48.0
			elif _shot_idx == 5:
				var p_pos := _get_van_exit_pos()
				var yaw_f := Basis(Vector3.UP, _player._yaw)
				var from_p := _van_node.to_global(Vector3(-3.8, 2.35, -5.8)) if _van_node != null else p_pos + Vector3(3.0, 2.8, 5.5)
				var to_p := p_pos + Vector3(0.0, 1.48, 0.0) + (yaw_f * Vector3(0.0, 0.0, 2.4))
				var look_from := _van_node.to_global(Vector3(0.5, 1.25, 0.0)) if _van_node != null else _crash_origin
				var look_to := p_pos + Vector3(0.0, 1.32, 0.0) + (yaw_f * Vector3(0.0, 0.0, -5.0))
				_player.camera_pivot.global_position = from_p.lerp(to_p, u)
				_player.camera_pivot.look_at(look_from.lerp(look_to, u), Vector3.UP)
				if _player.camera != null: _player.camera.fov = lerpf(44.0, _orig_fov, u)
				var bar_pct: float = 0.115
				if raw_u > 0.58:
					var r := clampf((raw_u - 0.58) / 0.42, 0.0, 1.0)
					bar_pct = lerpf(0.115, 0.0, r * r * (3.0 - 2.0 * r))
				_bar_top.anchor_bottom = bar_pct
				_bar_bot.anchor_top = 1.0 - bar_pct

	if _screen_fx_mat != null:
		_screen_fx_mat.set_shader_parameter("time_sec", escape_timer_sec)
		_screen_fx_mat.set_shader_parameter("rain_amount", glass_rain_amt)
		_screen_fx_mat.set_shader_parameter("wiper_l_phase", wiper_phase)
		_screen_fx_mat.set_shader_parameter("wiper_r_phase", wiper_phase)
		_screen_fx_mat.set_shader_parameter("crack_amount", glass_crack_amt)
		_screen_fx_mat.set_shader_parameter("aberration", impact_aberration)

	if _title_box != null:
		if _shot_idx == 5:
			_title_box.visible = true
			_title_box.modulate.a = minf(clampf(_shot_t / 0.9, 0.0, 1.0), clampf((dur - _shot_t) / 1.1, 0.0, 1.0))
		else:
			_title_box.visible = false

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

	# Fullscreen optical pass: refracting rain drops + wiper arcs + shattered glass + grain + vignette
	var fx_rect := ColorRect.new()
	fx_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := ResourceLoader.load("res://shaders/windshield_rain.gdshader") as Shader
	_screen_fx_mat = ShaderMaterial.new()
	_screen_fx_mat.shader = sh
	fx_rect.material = _screen_fx_mat
	root.add_child(fx_rect)

	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.color = Color(0.80, 0.92, 1.0, 0.0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_flash_rect)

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
