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

# Real-time 6-shot animated opening film (~34.5s) with multi-cut crash choreography:
# Shots 0-2 play on an isolated wet-PBR Cascade highway stage (26 m/s scrolling asphalt_02 +
# forest_ground_04 shoulders, SSR wet puddle reflections, GPU rain streaks, live animated
# driver + rotating steering wheel, 2K PBR stalking Woodland Being, whip-cut panic reaction,
# braking nose-dive, transformer arc flash, shattered windshield overlay, crash + tinnitus audio).
# Shots 3-5 wake inside the REAL wrecked Km 0 OD-green truck past fallen squadmates with radiator
# steam & sparks, dolly through the open rear bay, hit DEAD RECKONING title, and glide into play.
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

# Temporary animated wet-highway driving stage (destroyed right after Shot 2 blackout!)
var _drive_stage: Node3D = null
var _drive_van: Node3D = null
var _road_mat: StandardMaterial3D = null
var _shoulder_mat: StandardMaterial3D = null
var _drive_props: Array[Node3D] = []
var _drive_being: Node3D = null
var _drive_strobe_a: OmniLight3D = null
var _drive_strobe_b: OmniLight3D = null
var _drive_flash: OmniLight3D = null
var _drive_panic_lt: OmniLight3D = null
var _drive_cam: Camera3D = null
var _drv_miller_skel: Skeleton3D = null
var _drv_pass_holder: Node3D = null
var _drv_wheel_pivot: Node3D = null
var _drive_rain: GPUParticles3D = null

# Post-crash atmosphere FX (steam + spark bursts + rain on real wreck)
var _wreck_fx_root: Node3D = null
var _wreck_rain: GPUParticles3D = null

# Synthesized crash / tinnitus AudioStreamPlayers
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
var _crack_overlay: Control
var _grain_mat: ShaderMaterial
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

	# 2K Poly Haven wet asphalt highway with procedural puddle roughness for true SSR streaks
	_road_mat = StandardMaterial3D.new()
	var a_diff := ResourceLoader.load("res://assets/textures/asphalt_02/asphalt_02_Diffuse.png") as Texture2D
	var a_norm := ResourceLoader.load("res://assets/textures/asphalt_02/asphalt_02_nor_gl.png") as Texture2D
	var a_rough := ResourceLoader.load("res://assets/textures/asphalt_02/asphalt_02_Rough.png") as Texture2D
	var a_ao := ResourceLoader.load("res://assets/textures/asphalt_02/asphalt_02_AO.png") as Texture2D
	_road_mat.albedo_color = Color(0.38, 0.40, 0.44)
	_road_mat.albedo_texture = a_diff
	if a_norm != null:
		_road_mat.normal_enabled = true
		_road_mat.normal_texture = a_norm
		_road_mat.normal_scale = 1.45
	if a_ao != null:
		_road_mat.ao_enabled = true
		_road_mat.ao_texture = a_ao
	_road_mat.roughness = 0.22
	if a_rough != null:
		_road_mat.roughness_texture = a_rough
	_road_mat.metallic_specular = 0.90
	_road_mat.clearcoat_enabled = true
	_road_mat.clearcoat = 0.86
	_road_mat.clearcoat_roughness = 0.07
	_road_mat.uv1_scale = Vector3(2.4, ROAD_TEX_REPEAT_Z, 1.0)
	_road_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var road := MeshInstance3D.new()
	var rplane := PlaneMesh.new()
	rplane.size = Vector2(11.2, LOOP_LEN_M)
	rplane.subdivide_width = 8
	rplane.subdivide_depth = 32
	road.mesh = rplane
	road.position = Vector3(0.0, 0.0, 0.0)
	road.material_override = _road_mat
	_drive_stage.add_child(road)

	# 2K Poly Haven wet forest-floor shoulders catching headlight grazing light
	_shoulder_mat = StandardMaterial3D.new()
	var f_diff := ResourceLoader.load("res://assets/textures/forest_ground_04/forest_ground_04_Diffuse.png") as Texture2D
	var f_norm := ResourceLoader.load("res://assets/textures/forest_ground_04/forest_ground_04_nor_gl.png") as Texture2D
	var f_rough := ResourceLoader.load("res://assets/textures/forest_ground_04/forest_ground_04_Rough.png") as Texture2D
	_shoulder_mat.albedo_color = Color(0.45, 0.43, 0.39)
	_shoulder_mat.albedo_texture = f_diff
	if f_norm != null:
		_shoulder_mat.normal_enabled = true
		_shoulder_mat.normal_texture = f_norm
		_shoulder_mat.normal_scale = 1.4
	_shoulder_mat.roughness = 0.62
	if f_rough != null:
		_shoulder_mat.roughness_texture = f_rough
	_shoulder_mat.clearcoat_enabled = true
	_shoulder_mat.clearcoat = 0.35
	_shoulder_mat.clearcoat_roughness = 0.22
	_shoulder_mat.uv1_scale = Vector3(3.2, ROAD_TEX_REPEAT_Z * 0.9, 1.0)
	for sx in [-12.5, 12.5]:
		var sh := MeshInstance3D.new()
		var sp := PlaneMesh.new(); sp.size = Vector2(14.5, LOOP_LEN_M)
		sh.mesh = sp; sh.position = Vector3(sx, -0.04, 0.0); sh.material_override = _shoulder_mat
		_drive_stage.add_child(sh)

	# Dashed yellow centerline, reflective amber cat-eye markers, guardrails & dense Cascade pines
	var line_mat := StandardMaterial3D.new()
	line_mat.albedo_color = Color(0.76, 0.58, 0.14)
	line_mat.roughness = 0.32
	line_mat.clearcoat_enabled = true
	line_mat.clearcoat = 0.75
	var reflector_mat := StandardMaterial3D.new()
	reflector_mat.albedo_color = Color(1.0, 0.66, 0.14)
	reflector_mat.emission_enabled = true
	reflector_mat.emission = Color(1.0, 0.58, 0.10)
	reflector_mat.emission_energy_multiplier = 2.6
	var guard_mat := StandardMaterial3D.new()
	guard_mat.albedo_color = Color(0.28, 0.30, 0.31)
	guard_mat.roughness = 0.38
	guard_mat.metallic = 0.68
	guard_mat.clearcoat_enabled = true
	guard_mat.clearcoat = 0.55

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
		var sm := BoxMesh.new(); sm.size = Vector3(0.16, 0.02, 3.2)
		stripe.mesh = sm; stripe.position = Vector3(0.0, 0.015, 0.0); stripe.material_override = line_mat
		prop_row.add_child(stripe)
		# Center cat-eye reflector stud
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
			var rm := BoxMesh.new(); rm.size = Vector3(0.08, 0.28, LOOP_LEN_M / 20.0 + 0.12)
			rail.mesh = rm; rail.position = Vector3(side * 5.1, 0.62, 0.0); rail.material_override = guard_mat
			prop_row.add_child(rail)
			var tr_n: Node3D
			if pine_mesh != null:
				var mi := MeshInstance3D.new(); mi.mesh = pine_mesh
				mi.scale = Vector3.ONE * (1.0 + float(i % 4) * 0.20)
				tr_n = mi
			else:
				var mi := MeshInstance3D.new(); var cm := CylinderMesh.new()
				cm.top_radius = 0.0; cm.bottom_radius = 2.6; cm.height = 14.0
				mi.mesh = cm; mi.position.y = 7.0; tr_n = mi
			# Keep camera-side trees (+X) clear of the Shot 0 chase lens
			var lateral_base: float = 13.5 if side > 0.0 else 7.0
			tr_n.position = Vector3(side * (lateral_base + float((i * 7) % 5)), 0.0, float((i % 3) - 1) * 1.4)
			tr_n.rotation.y = float(i) * 1.3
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

	# Seats facing -Z (yaw = 0.0 with PosedBodyBuilder's internal inst.y = PI!):
	# Miller's hip at (-0.47, 0.34, -1.26) -> hands hit wheel rim at (-0.47, 1.29, -1.645) within 1.5 cm!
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
		# Hide interaction collider on driving dummy
		for ch in m_holder.find_children("*", "CollisionShape3D", true, false):
			ch.queue_free()

	_drv_pass_holder = Node3D.new()
	_drv_pass_holder.name = "DrivePassengerDummy"
	_drive_van.add_child(_drv_pass_holder)
	PosedBodyBuilder.spawn_posed_body_vignette(_drv_pass_holder, Vector3(0.47, 0.36, -1.26), 0.0, dummy_squad[1], 91)

	# High-beam headlights cutting volumetric mist + cool green dash glow + oncoming panic light!
	for hx in [-0.78, 0.78]:
		var sp := SpotLight3D.new()
		sp.position = Vector3(hx, 0.94, -2.98)
		sp.rotation_degrees = Vector3(-2.5, 0.0, 0.0)
		sp.light_color = Color(1.0, 0.94, 0.80)
		sp.light_energy = 24.0
		sp.light_volumetric_fog_energy = 8.5
		sp.spot_range = 75.0
		sp.spot_angle = 38.0
		sp.shadow_enabled = true
		_drive_van.add_child(sp)
	var dash_lt := OmniLight3D.new()
	dash_lt.position = Vector3(-0.46, 1.18, -1.68)
	dash_lt.light_color = Color(0.26, 0.82, 0.56)
	dash_lt.light_energy = 0.62
	dash_lt.omni_range = 2.6
	_drive_van.add_child(dash_lt)

	# Subtle warm rim light inside the cab during Shot 2 panic close-up
	_drive_panic_lt = OmniLight3D.new()
	_drive_panic_lt.position = Vector3(-0.46, 1.62, -2.05)
	_drive_panic_lt.light_color = Color(0.95, 0.86, 0.72)
	_drive_panic_lt.light_energy = 0.0
	_drive_panic_lt.omni_range = 3.8
	_drive_van.add_child(_drive_panic_lt)

	_drive_strobe_a = OmniLight3D.new()
	_drive_strobe_a.position = Vector3(-0.48, 2.95, -0.95)
	_drive_strobe_a.light_color = Color(1.0, 0.48, 0.08); _drive_strobe_a.light_energy = 4.6
	_drive_strobe_a.light_volumetric_fog_energy = 3.6; _drive_strobe_a.omni_range = 20.0
	_drive_van.add_child(_drive_strobe_a)

	_drive_strobe_b = OmniLight3D.new()
	_drive_strobe_b.position = Vector3(0.48, 2.95, -0.95)
	_drive_strobe_b.light_color = Color(1.0, 0.10, 0.08); _drive_strobe_b.light_energy = 4.0
	_drive_strobe_b.light_volumetric_fog_energy = 3.2; _drive_strobe_b.omni_range = 18.0
	_drive_van.add_child(_drive_strobe_b)

	_drive_flash = OmniLight3D.new()
	_drive_flash.position = Vector3(0.0, 2.0, -5.2)
	_drive_flash.light_color = Color(0.62, 0.86, 1.0); _drive_flash.light_energy = 0.0; _drive_flash.omni_range = 38.0
	_drive_stage.add_child(_drive_flash)

	# Keep Woodland Being's REAL 2K PBR wet charred bark textures (no flat brown override!)
	var bps := ResourceLoader.load("res://assets/models/entities/woodland_being_hd.glb") as PackedScene
	if bps != null:
		_drive_being = bps.instantiate() as Node3D
		_drive_being.scale = Vector3(1.02, 1.18, 1.02)
		_drive_being.position = Vector3(-2.6, 0.0, -48.0)
		_drive_being.visible = false
		for mi in _drive_being.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if m.mesh == null: continue
			for s in range(m.mesh.get_surface_count()):
				var orig := m.get_active_material(s)
				if orig is StandardMaterial3D:
					var dup := (orig as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.roughness = 0.62
					dup.clearcoat_enabled = true
					dup.clearcoat = 0.42
					dup.clearcoat_roughness = 0.24
					dup.rim_enabled = true
					dup.rim = 0.35
					m.set_surface_override_material(s, dup)
		_drive_stage.add_child(_drive_being)

	_drive_cam = Camera3D.new()
	_drive_cam.fov = 44.0
	_drive_cam.near = 0.08
	_drive_cam.far = 240.0
	_drive_stage.add_child(_drive_cam)
	_drive_cam.current = true

	# Heavy night storm rain streaking across headlight beams (far enough ahead to never block lens!)
	_drive_rain = _make_rain_particles(950, Vector3(18.0, 9.0, 26.0), Vector3(-1.4, -22.0, 14.0))
	_drive_rain.position = Vector3(0.0, 3.0, -14.0)
	_drive_cam.add_child(_drive_rain)


func _setup_driving_steering_pivot(van_inst: Node3D) -> void:
	# Pivot at steering wheel center inside cargo_van.glb so the wheel rotates in sync with Miller's hands!
	var pivot := Node3D.new()
	pivot.name = "SteeringWheelPivot"
	pivot.position = Vector3(-1.645, 1.21, 0.46)
	van_inst.add_child(pivot)
	var wheel_names := ["Cab steering wheel rim", "Cab steering wheel boss", "Cab steering spoke", "Cab steering spoke_001", "Cab steering spoke_002"]
	var found: Array[Node3D] = []
	for wn in wheel_names:
		var node := van_inst.find_child(wn, true, false) as Node3D
		if node != null:
			found.append(node)
	if found.is_empty():
		pivot.queue_free()
		return
	for wn_node in found:
		var xf := wn_node.transform
		var p := wn_node.get_parent()
		while p != null and p != van_inst:
			if p is Node3D:
				xf = (p as Node3D).transform * xf
			p = p.get_parent()
		wn_node.owner = null
		wn_node.get_parent().remove_child(wn_node)
		pivot.add_child(wn_node)
		wn_node.transform = Transform3D(Basis.IDENTITY, -pivot.position) * xf
	_drv_wheel_pivot = pivot


func _build_wreck_fx() -> void:
	if _van_node == null or not is_instance_valid(_van_node):
		return
	_wreck_fx_root = Node3D.new()
	_wreck_fx_root.name = "CutsceneWreckFX"
	_van_node.add_child(_wreck_fx_root)

	# Heavy storm rain drifting past the wrecked truck & crimson flare
	_wreck_rain = _make_rain_particles(950, Vector3(16.0, 10.0, 16.0), Vector3(-1.2, -16.0, 2.2))
	_wreck_rain.position = Vector3(0.0, 4.5, 0.0)
	_wreck_fx_root.add_child(_wreck_rain)

	# Rising soft wispy steam plume from the crushed radiator hood (radial alpha cloud!)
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
	var s_quad := QuadMesh.new()
	s_quad.size = Vector2(1.05, 1.05)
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
	qm.size = Vector2(0.008, 0.40)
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
	_drv_miller_skel = null
	_drv_pass_holder = null
	_drv_wheel_pivot = null
	_drive_rain = null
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
	if _flash_rect != null:
		_flash_rect.color.a = lerpf(_flash_rect.color.a, 0.0, minf(1.0, delta * 12.0))

	# Scroll wet PBR highway, animate driver & steering wheel during Shots 0-2
	if _shot_idx <= 2 and _drive_stage != null:
		var spd: float = ROAD_SPEED_MPS
		var steer_norm: float = sin(escape_timer_sec * 1.15) * 0.14
		var panic_norm: float = 0.0
		var look_yaw: float = sin(escape_timer_sec * 0.7) * 6.0
		if _shot_idx == 2:
			if raw_u > 0.36 and raw_u <= 0.56:
				var pu := clampf((raw_u - 0.36) / 0.16, 0.0, 1.0)
				panic_norm = pu
				steer_norm = lerpf(0.05, -0.95, pu * pu)
				look_yaw = lerpf(4.0, -2.0, pu)
			elif raw_u > 0.56:
				panic_norm = 1.0
				steer_norm = -1.0
				spd = ROAD_SPEED_MPS * clampf(1.0 - (raw_u - 0.56) / 0.22, 0.12, 1.0)

		_drive_z_accum += spd * delta
		var uv_step: float = spd * delta * (ROAD_TEX_REPEAT_Z / LOOP_LEN_M)
		if _road_mat != null:
			_road_mat.uv1_offset.y -= uv_step
		if _shoulder_mat != null:
			_shoulder_mat.uv1_offset.y -= uv_step * 0.9

		for pr in _drive_props:
			pr.position.z += spd * delta
			if pr.position.z > LOOP_LEN_M * 0.5:
				pr.position.z -= LOOP_LEN_M

		# Live animated driver rig + steering wheel rotation!
		if _drv_miller_skel != null:
			SkeletonPoseController.update_driving_rig(_drv_miller_skel, escape_timer_sec, steer_norm, look_yaw, panic_norm)
		if _drv_wheel_pivot != null:
			_drv_wheel_pivot.rotation.x = steer_norm * 0.65

		if _drive_van != null:
			var road_vib := sin(_drive_z_accum * 0.85) * 0.028 + sin(_drive_z_accum * 2.3) * 0.011
			var brake_pitch := -0.058 * clampf((raw_u - 0.54) / 0.12, 0.0, 1.0) if _shot_idx == 2 else 0.0
			_drive_van.position.y = road_vib
			if _shot_idx < 2:
				_drive_van.rotation = Vector3(sin(_drive_z_accum * 0.5) * 0.008, 0.0, steer_norm * -0.04 + sin(_drive_z_accum * 0.42) * 0.010)
			else:
				_drive_van.rotation.x = brake_pitch

		if _drive_strobe_a != null and _drive_strobe_b != null:
			var st_pulse := sin(escape_timer_sec * 8.4)
			_drive_strobe_a.light_energy = 4.8 if st_pulse > 0.0 else 0.35
			_drive_strobe_b.light_energy = 4.4 if st_pulse <= 0.0 else 0.35

		if _shot_idx == 0:
			# Wide rolling exterior chase showcasing rain-soaked OD-green truck, SSR wet road & strobe
			_drive_cam.fov = lerpf(45.0, 41.0, u)
			_drive_cam.global_position = _drive_stage.global_position + Vector3(lerpf(9.4, 7.2, u), lerpf(1.95, 2.50, u), lerpf(7.4, -6.2, u))
			_drive_cam.look_at(_drive_van.global_position + Vector3(0.0, 1.28, -0.4), Vector3.UP)
			_drive_cam.rotation.z = 0.0
			_fade_rect.color.a = clampf(1.0 - (_shot_t / 1.0), 0.0, 1.0)
		elif _shot_idx == 1:
			# Inside the moving cab: pan smoothly from animated Sgt. Miller at the wheel out onto wet road
			if _drv_pass_holder != null: _drv_pass_holder.visible = false
			_drive_cam.fov = 66.0
			_drive_cam.global_position = _drive_van.global_position + Vector3(0.44, 1.48, -1.24)
			var miller_look := Vector3(-0.47, 1.36, -1.36)
			var road_look := Vector3(-0.10, 1.30, -14.0)
			var pan_t := clampf((u - 0.14) / 0.68, 0.0, 1.0)
			var pan_s := pan_t * pan_t * (3.0 - 2.0 * pan_t)
			_drive_cam.look_at(_drive_van.global_position + miller_look.lerp(road_look, pan_s), Vector3.UP)
			_drive_cam.rotation.z = 0.0
			_fade_rect.color.a = 0.0
		elif _shot_idx == 2:
			# MULTI-CUT THRILLER CRASH:
			if _drv_pass_holder != null: _drv_pass_holder.visible = true
			if _drive_being != null:
				_drive_being.visible = true
				# Steps sideways from behind left pines right into the oncoming high beams with lurching posture!
				var bx := lerpf(-3.2, 0.9, clampf(raw_u * 2.2, 0.0, 1.0))
				var bz := lerpf(-44.0, -7.5, clampf(raw_u * 1.45, 0.0, 1.0))
				_drive_being.position = Vector3(bx, 0.0, bz)
				_drive_being.rotation = Vector3(0.08 + sin(escape_timer_sec * 9.0) * 0.05, 0.12, sin(escape_timer_sec * 7.0) * 0.09)

			if raw_u < 0.36:
				# Cut A: Low rushing windshield POV spotting the wet 2K PBR entity in high beams
				if _drive_panic_lt != null: _drive_panic_lt.light_energy = 0.0
				_drive_cam.fov = lerpf(56.0, 48.0, raw_u / 0.36)
				_drive_cam.global_position = _drive_van.global_position + Vector3(0.0, 1.44, -2.08)
				_drive_cam.look_at(_drive_van.global_position + Vector3(lerpf(-0.6, -0.1, raw_u / 0.36), 1.32, -16.0), Vector3.UP)
				_drive_cam.rotation.z = 0.0
				_fade_rect.color.a = 0.0
			elif raw_u < 0.56:
				# Cut B: Whip-cut close-up onto Sgt. Miller panicking & yanking the steering wheel left!
				if not _screech_sfx_fired:
					_screech_sfx_fired = true
					if _sfx_crash_player != null and _sfx_crash_player.stream != null:
						_sfx_crash_player.play()
				var cu := (raw_u - 0.36) / 0.20
				if _drive_panic_lt != null: _drive_panic_lt.light_energy = lerpf(0.25, 0.68, cu)
				_drive_cam.fov = lerpf(44.0, 36.0, cu)
				var jitter := Vector3(sin(escape_timer_sec * 52.0), cos(escape_timer_sec * 47.0), 0.0) * 0.025 * cu
				_drive_cam.global_position = _drive_van.global_position + Vector3(0.18, 1.44, -1.78) + jitter
				_drive_cam.look_at(_drive_van.global_position + Vector3(-0.47, 1.42, -1.26), Vector3.UP)
				_drive_cam.rotation.z = -0.07 * cu
				_fade_rect.color.a = 0.0
			else:
				# Cut C: Braking nose-dive, wild swerve, transformer arc flash, glass crack & hard cut to black!
				if _drive_panic_lt != null: _drive_panic_lt.light_energy = 0.0
				var iu := clampf((raw_u - 0.56) / 0.18, 0.0, 1.0)
				if _drive_van != null:
					_drive_van.position.x = 1.6 - iu * 3.1
					_drive_van.rotation.y = iu * 0.48
					_drive_van.rotation.z = iu * 0.34
				var shake := Vector3(sin(escape_timer_sec * 64.0), cos(escape_timer_sec * 71.0), 0.0) * (0.09 + 0.14 * iu)
				_drive_cam.fov = lerpf(58.0, 74.0, iu)
				_drive_cam.global_position = _drive_van.global_position + Vector3(-0.08, 1.48, -2.06) + shake
				_drive_cam.look_at(_drive_van.global_position + Vector3(-0.2 + iu * 0.6, 1.24 - iu * 0.35, -14.0), Vector3.UP)
				_drive_cam.rotation.z = iu * 0.42
				# Electric blue transformer arc flash + glass crack overlay right on pole impact!
				if raw_u >= 0.65 and raw_u < 0.74:
					if _drive_flash != null: _drive_flash.light_energy = 32.0
					if _flash_rect != null: _flash_rect.color = Color(0.76, 0.90, 1.0, 0.62)
					if _crack_overlay != null: _crack_overlay.visible = true
					impact_aberration = 0.016
				if raw_u >= 0.72 and not _tinnitus_sfx_fired:
					_tinnitus_sfx_fired = true
					if _sfx_tinnitus_player != null and _sfx_tinnitus_player.stream != null:
						_sfx_tinnitus_player.play()
				_fade_rect.color.a = 1.0 if raw_u > 0.74 else 0.0
	else:
		# Shots 3-5 inside/around REAL Km 0 wrecked OD-green truck with dead squadmates, rain, steam & sparks!
		if _drive_stage != null:
			_destroy_driving_stage()
		if _crack_overlay != null:
			_crack_overlay.visible = false
		if _wreck_rain != null and is_instance_valid(_wreck_rain):
			# Keep rain out of the enclosed steel cargo bay interior dolly (Shot 4)
			_wreck_rain.visible = (_shot_idx != 4)
		if _player != null and _player.camera_pivot != null:
			if _shot_idx == 3:
				# Eyelid blink wake-up INSIDE the wrecked cab turning onto dead slumped Sgt. Miller!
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

	if _grain_mat != null:
		_grain_mat.set_shader_parameter("time_seed", escape_timer_sec)
		_grain_mat.set_shader_parameter("aberration", impact_aberration)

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


class _GlassCrackControl:
	extends Control
	func _draw() -> void:
		var sz := size
		var origin := sz * Vector2(0.56, 0.42)
		var rng := RandomNumberGenerator.new()
		rng.seed = 199804
		var col_main := Color(0.92, 0.97, 1.0, 0.78)
		var col_sub := Color(0.76, 0.88, 0.98, 0.46)
		var col_frost := Color(0.84, 0.94, 1.0, 0.16)
		var spokes: Array[Vector2] = []
		var count: int = 16
		for i in range(count):
			var ang: float = (TAU * float(i) / float(count)) + rng.randf_range(-0.14, 0.14)
			var dir := Vector2(cos(ang), sin(ang))
			spokes.append(dir)
			var cur: Vector2 = origin
			var seg_len: float = 28.0
			for s in range(7):
				var jitter := Vector2(rng.randf_range(-16.0, 16.0), rng.randf_range(-16.0, 16.0))
				var nxt: Vector2 = cur + dir * seg_len + jitter
				draw_line(cur, nxt, col_main if s < 3 else col_sub, maxf(0.9, 2.4 - float(s) * 0.25), true)
				# Irregular secondary fork cracks
				if s in [1, 3] and rng.randf() < 0.70:
					var f_dir := dir.rotated(rng.randf_range(-0.65, 0.65))
					draw_line(nxt, nxt + f_dir * rng.randf_range(42.0, 118.0), col_sub, 1.05, true)
				cur = nxt
				seg_len *= 1.38
		# Jagged spiderweb cross-links connecting adjacent spokes (no smooth geometric circles!)
		var rings: Array[float] = [38.0, 86.0, 152.0]
		for ring_idx in range(rings.size()):
			var base_d: float = rings[ring_idx]
			for i in range(count):
				if rng.randf() < 0.22: continue
				var p0: Vector2 = origin + spokes[i] * (base_d * rng.randf_range(0.72, 1.24))
				var p1: Vector2 = origin + spokes[(i + 1) % count] * (base_d * rng.randf_range(0.72, 1.28))
				draw_line(p0, p1, col_sub if ring_idx > 0 else col_main, 1.0 if ring_idx > 0 else 1.5, true)
		draw_circle(origin, 14.0, col_frost)


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Subtle 35mm film grain + soft anamorphic vignette + impact chromatic split
	var grain_rect := ColorRect.new()
	grain_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	grain_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float time_seed = 0.0;
uniform float aberration = 0.0;
float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 ctr = uv - vec2(0.5);
	float dist = length(ctr);
	vec3 col;
	if (aberration > 0.0001) {
		float off = aberration * dist * 2.0;
		col.r = texture(screen_tex, uv + ctr * off).r;
		col.g = texture(screen_tex, uv).g;
		col.b = texture(screen_tex, uv - ctr * off).b;
	} else {
		col = texture(screen_tex, uv).rgb;
	}
	float g = (hash(uv * vec2(1600.0, 900.0) + fract(time_seed * 17.3) * 100.0) - 0.5) * 0.032;
	float vig = 1.0 - smoothstep(0.45, 0.96, dist) * 0.42;
	col = clamp((col + g) * vig, 0.0, 1.0);
	COLOR = vec4(col, 1.0);
}
"""
	_grain_mat = ShaderMaterial.new()
	_grain_mat.shader = sh
	grain_rect.material = _grain_mat
	root.add_child(grain_rect)

	_crack_overlay = _GlassCrackControl.new()
	_crack_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_crack_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crack_overlay.visible = false
	root.add_child(_crack_overlay)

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
