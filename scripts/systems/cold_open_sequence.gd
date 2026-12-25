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

# Real-time 6-shot animated opening film (~34.5s) with physically simulated crash dynamics:
# - Grounded wet-PBR Cascade highway (asphalt_02 + puddles + ripples + SSR), zero floating cones
# - 4 rolling & steering wheels emitting GPU rooster-tail water spray across wet puddles
# - Flush windshield-plane animated 3D wipers synced with refracting raindrop shader
# - Motionless grounded 2.5m 2K PBR Woodland Being scrolling strictly with the asphalt (zero hopping/sliding!)
# - 2D rigid-body vehicle crash solver (brake nose-dive, lateral friction, guardrail impulse rebound, pole hit)
# - Real colliding N-particle simulation (~1,600+ GPU particles bouncing off road & guardrail colliders):
#     tire water spray, guardrail steel spark shower, 3D tumbling shattered safety glass,
#     wood/mud debris chunks, transformer electric arc sparks, and impact dust/steam cloud!
const SHOT_DURS: Array[float] = [5.5, 5.7, 6.0, 6.2, 5.8, 5.3]
const DRIVE_STAGE_Y: float = 340.0
const ROAD_SPEED_MPS: float = 26.0
const LOOP_LEN_M: float = 160.0
const ROAD_TEX_REPEAT_Z: float = 32.0
const WHEEL_RADIUS: float = 0.359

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
var _drive_pole: Node3D = null
var _drive_strobe_a: OmniLight3D = null
var _drive_strobe_b: OmniLight3D = null
var _drive_flash: OmniLight3D = null
var _drive_scrape_lt: OmniLight3D = null
var _drive_panic_lt: OmniLight3D = null
var _drive_cam: Camera3D = null
var _drive_dof: CameraAttributesPractical = null
var _drv_miller_skel: Skeleton3D = null
var _drv_pass_holder: Node3D = null
var _drv_wheel_pivot: Node3D = null
var _drv_wiper_l: Node3D = null
var _drv_wiper_r: Node3D = null
var _drv_tire_pivots: Array[Node3D] = []
var _drv_front_steer_pivots: Array[Node3D] = []
var _drive_rain: GPUParticles3D = null
var _road_scroll_v: float = 0.0
var _wheel_spin_rad: float = 0.0

# N-particle physics emitters for the crash
var _spray_emitters: Array[GPUParticles3D] = []
var _guardrail_sparks: GPUParticles3D = null
var _glass_shards: GPUParticles3D = null
var _debris_chunks: GPUParticles3D = null
var _pole_arc_sparks: GPUParticles3D = null
var _impact_smoke: GPUParticles3D = null

# Real 2D rigid-body vehicle crash state
var _phys_x: float = 1.6
var _phys_vx: float = 0.0
var _phys_fwd_spd: float = ROAD_SPEED_MPS
var _phys_yaw: float = 0.0
var _phys_yaw_rate: float = 0.0
var _phys_pitch: float = 0.0
var _phys_roll: float = 0.0
var _guardrail_hit: bool = false
var _pole_hit: bool = false
var _crash_phase_t: float = 0.0

var _wreck_fx_root: Node3D = null
var _wreck_rain: GPUParticles3D = null

var _sfx_crash_player: AudioStreamPlayer = null
var _sfx_tinnitus_player: AudioStreamPlayer = null

var _shot_idx: int = 0
var _shot_t: float = 0.0
var _orig_fov: float = 68.0
var _orig_graphics_quality: String = "high"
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
	# Boost Forward+ pipeline to Ultra (SDFGI + SSIL + SSAO + SSR + Volumetric Fog) for cutscene!
	_orig_graphics_quality = GameSettingsService.get_service().graphics_quality
	if _orig_graphics_quality != "ultra":
		GameSettingsService.get_service().graphics_quality = "ultra"
		var we := get_tree().get_root().find_child("CascadeAtmosphere", true, false) as WorldEnvironment
		if we != null and we.environment != null:
			we.environment.sdfgi_enabled = true
			we.environment.ssil_enabled = true
			we.environment.ssao_enabled = true
			we.environment.ssao_intensity = 2.6
			we.environment.ssr_enabled = true
			we.environment.volumetric_fog_enabled = true
			we.environment.glow_bloom = 0.06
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
	if _sfx_crash_player != null: _sfx_crash_player.stop()
	if _sfx_tinnitus_player != null: _sfx_tinnitus_player.stop()
	if _audio != null: _audio.force_sheltered = false
	if GameSettingsService.get_service().graphics_quality != _orig_graphics_quality:
		GameSettingsService.get_service().graphics_quality = _orig_graphics_quality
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

	# Cool slate moonlight rim/fill carving the wet OD-green truck panels & pines cleanly
	var moon_rim := DirectionalLight3D.new()
	moon_rim.rotation_degrees = Vector3(-28.0, -135.0, 0.0)
	moon_rim.light_color = Color(0.54, 0.68, 0.88)
	moon_rim.light_energy = 0.72
	moon_rim.shadow_enabled = false
	_drive_stage.add_child(moon_rim)

	# Wet puddle asphalt shader with animated raindrop ripples & SSR reflections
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
	road.material_override = _road_shader_mat
	_drive_stage.add_child(road)

	# Real GPU particle bounce colliders: asphalt plane + left/right steel guardrails!
	var col_road := GPUParticlesCollisionBox3D.new()
	col_road.size = Vector3(40.0, 1.0, 180.0)
	col_road.position = Vector3(0.0, -0.5, 0.0)
	_drive_stage.add_child(col_road)

	for side in [-1.0, 1.0]:
		var col_rail := GPUParticlesCollisionBox3D.new()
		col_rail.size = Vector3(0.45, 1.1, 180.0)
		col_rail.position = Vector3(side * 5.2, 0.55, 0.0)
		_drive_stage.add_child(col_rail)

	# 2K Poly Haven wet forest-floor shoulders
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

	# Dense double-layered pine forest corridor + smooth rolling fog bank (zero sharp cone seams!)
	var line_mat := StandardMaterial3D.new()
	line_mat.albedo_color = Color(0.78, 0.60, 0.14); line_mat.roughness = 0.28
	line_mat.clearcoat_enabled = true; line_mat.clearcoat = 0.85
	var reflector_mat := StandardMaterial3D.new()
	reflector_mat.albedo_color = Color(1.0, 0.66, 0.14)
	reflector_mat.emission_enabled = true; reflector_mat.emission = Color(1.0, 0.58, 0.10)
	reflector_mat.emission_energy_multiplier = 3.2
	var guard_mat := StandardMaterial3D.new()
	guard_mat.albedo_color = Color(0.32, 0.34, 0.36); guard_mat.roughness = 0.32; guard_mat.metallic = 0.72
	guard_mat.clearcoat_enabled = true; guard_mat.clearcoat = 0.62

	var pine_mesh: Mesh = null
	var pine_ps := ResourceLoader.load("res://assets/models/trees_hd/baked/pnw_fir_01.res")
	if pine_ps is Mesh: pine_mesh = pine_ps as Mesh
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
			var lateral_base: float = 14.5 if side > 0.0 else 6.4
			var layers: int = 2 if side > 0.0 else 3
			for layer_idx in range(layers):
				var tr_n: Node3D
				if pine_mesh != null:
					var mi := MeshInstance3D.new(); mi.mesh = pine_mesh
					mi.scale = Vector3.ONE * (1.05 + float((i + layer_idx * 3) % 4) * 0.28)
					tr_n = mi
				else:
					var mi := MeshInstance3D.new(); var cm := CylinderMesh.new()
					cm.top_radius = 0.0; cm.bottom_radius = 2.6; cm.height = 14.0
					mi.mesh = cm; mi.position.y = 7.0; tr_n = mi
				tr_n.position = Vector3(side * (lateral_base + float(layer_idx) * 5.8 + float((i * 7 + layer_idx * 3) % 4)), -0.2, float(((i + layer_idx) % 3) - 1) * 1.8)
				tr_n.rotation.y = float(i * 2 + layer_idx) * 1.3
				prop_row.add_child(tr_n)
		# Dark rocky forested embankment blocking empty orange horizon behind guardrails!
		if i % 3 == 0:
			var r_bank := AssetPlacement.load_scene(AssetPlacement.FOREST_BASE + "boulder_01/boulder_01.gltf")
			if r_bank != null:
				var rk := r_bank.instantiate() as Node3D
				rk.position = Vector3(-9.8 - float(i % 4), -0.6, 0.0)
				rk.scale = Vector3.ONE * (2.6 + float(i % 3) * 0.8)
				rk.rotation.y = float(i) * 1.7
				prop_row.add_child(rk)
		_drive_props.append(prop_row)

	# Full rain-soaked OD-green military transport moving forward along -Z
	_drive_van = Node3D.new()
	_drive_van.name = "DrivingMilVan"
	_drive_van.position = Vector3(_phys_x, 0.0, 0.0)
	_drive_stage.add_child(_drive_van)

	var vps := ResourceLoader.load("res://assets/models/vehicles/cargo_van.glb") as PackedScene
	if vps != null:
		var vi := vps.instantiate() as Node3D
		vi.rotation.y = -PI * 0.5 # front (-X) faces -Z highway forward!
		_drive_van.add_child(vi)
		VehicleWeathering.paint_military_transport(vi)
		_setup_driving_steering_pivot(vi)
		_setup_driving_wiper_pivots(vi)
		_setup_driving_wheel_pivots(vi)

	var rp := ReflectionProbe.new()
	rp.update_mode = ReflectionProbe.UPDATE_ONCE
	rp.box_projection = true
	rp.size = Vector3(28.0, 12.0, 36.0)
	rp.position = Vector3(0.0, 2.5, -2.0)
	rp.intensity = 1.25
	_drive_van.add_child(rp)

	# Seats facing -Z (yaw = 0.0): Miller wears matte PASGT helmet + goggles + comms!
	var dummy_squad := [
		{"id": "drv_m", "outfit": "squad", "pose": "seated_drive", "tag": "Driver", "pickup_id": "cs_d", "loot": "medkit", "obs": ""},
		{"id": "drv_p", "outfit": "squad", "pose": "seated_passenger", "tag": "Passenger", "pickup_id": "cs_p", "loot": "medkit", "obs": ""},
	]
	PosedBodyBuilder.spawn_posed_body_vignette(_drive_van, Vector3(-0.47, 0.34, -1.26), 0.0, dummy_squad[0], 90)
	var m_holder := _drive_van.get_node_or_null("FallenBody_drv_m_90")
	if m_holder != null:
		var sks := m_holder.find_children("*", "Skeleton3D", true, false)
		if not sks.is_empty(): _drv_miller_skel = sks[0] as Skeleton3D
		for ch in m_holder.find_children("*", "CollisionShape3D", true, false): ch.queue_free()

	_drv_pass_holder = Node3D.new()
	_drv_pass_holder.name = "DrivePassengerDummy"
	_drive_van.add_child(_drv_pass_holder)
	PosedBodyBuilder.spawn_posed_body_vignette(_drv_pass_holder, Vector3(0.47, 0.36, -1.26), 0.0, dummy_squad[1], 91)

	for hx in [-0.78, 0.78]:
		var sp := SpotLight3D.new()
		sp.position = Vector3(hx, 0.94, -2.98); sp.rotation_degrees = Vector3(-2.5, 0.0, 0.0)
		sp.light_color = Color(1.0, 0.94, 0.80); sp.light_energy = 26.0
		sp.light_volumetric_fog_energy = 8.5; sp.spot_range = 82.0; sp.spot_angle = 38.0
		sp.shadow_enabled = true
		_drive_van.add_child(sp)
	for tx in [-0.86, 0.86]:
		var tail_lt := OmniLight3D.new()
		tail_lt.position = Vector3(tx, 1.05, 3.25)
		tail_lt.light_color = Color(1.0, 0.10, 0.06); tail_lt.light_energy = 4.2
		tail_lt.light_volumetric_fog_energy = 2.6; tail_lt.omni_range = 10.5
		_drive_van.add_child(tail_lt)

	var dash_lt := OmniLight3D.new()
	dash_lt.position = Vector3(-0.46, 1.18, -1.68)
	dash_lt.light_color = Color(0.24, 0.88, 0.56); dash_lt.light_energy = 0.52; dash_lt.omni_range = 2.2
	_drive_van.add_child(dash_lt)

	_drive_panic_lt = OmniLight3D.new()
	_drive_panic_lt.position = Vector3(-0.46, 1.48, -1.85)
	_drive_panic_lt.light_color = Color(0.95, 0.84, 0.68); _drive_panic_lt.light_energy = 0.0; _drive_panic_lt.omni_range = 3.2
	_drive_van.add_child(_drive_panic_lt)

	_drive_strobe_a = OmniLight3D.new()
	_drive_strobe_a.position = Vector3(-0.48, 2.95, -0.95)
	_drive_strobe_a.light_color = Color(1.0, 0.48, 0.08); _drive_strobe_a.light_energy = 5.2
	_drive_strobe_a.light_volumetric_fog_energy = 3.8; _drive_strobe_a.omni_range = 22.0
	_drive_van.add_child(_drive_strobe_a)

	_drive_strobe_b = OmniLight3D.new()
	_drive_strobe_b.position = Vector3(0.48, 2.95, -0.95)
	_drive_strobe_b.light_color = Color(1.0, 0.10, 0.08); _drive_strobe_b.light_energy = 4.5
	_drive_strobe_b.light_volumetric_fog_energy = 3.2; _drive_strobe_b.omni_range = 20.0
	_drive_van.add_child(_drive_strobe_b)

	_drive_scrape_lt = OmniLight3D.new()
	_drive_scrape_lt.position = Vector3(-1.05, 0.65, -2.1)
	_drive_scrape_lt.light_color = Color(1.0, 0.60, 0.18); _drive_scrape_lt.light_energy = 0.0; _drive_scrape_lt.omni_range = 9.0
	_drive_van.add_child(_drive_scrape_lt)

	_drive_flash = OmniLight3D.new()
	_drive_flash.position = Vector3(-4.2, 4.5, -2.0)
	_drive_flash.light_color = Color(0.68, 0.88, 1.0); _drive_flash.light_energy = 0.0; _drive_flash.omni_range = 42.0
	_drive_stage.add_child(_drive_flash)

	# 4x Tire wet-asphalt rooster-tail water spray emitters (continuous during driving & amplified in skid!)
	for wc in [Vector3(-0.92, 0.14, -1.65), Vector3(0.92, 0.14, -1.65), Vector3(-0.92, 0.14, 2.25), Vector3(0.92, 0.14, 2.25)]:
		var sp_em := _make_tire_spray_emitter()
		sp_em.position = wc
		_drive_van.add_child(sp_em)
		_spray_emitters.append(sp_em)

	# Crash N-particle emitters (colliding against col_road & col_rail!)
	_build_crash_particle_rig()

	# Roadside wooden utility pole that the truck clips in Shot 2 Cut C!
	_drive_pole = Node3D.new()
	_drive_pole.position = Vector3(-5.15, 0.0, -48.0)
	_drive_pole.visible = false
	var pm := CylinderMesh.new(); pm.top_radius = 0.13; pm.bottom_radius = 0.16; pm.height = 8.4
	var pmi := MeshInstance3D.new(); pmi.mesh = pm; pmi.position.y = 4.2
	var pmat := StandardMaterial3D.new(); pmat.albedo_color = Color(0.20, 0.15, 0.11); pmat.roughness = 0.90
	pmi.material_override = pmat; _drive_pole.add_child(pmi)
	var xarm := MeshInstance3D.new(); var xm := BoxMesh.new(); xm.size = Vector3(2.2, 0.16, 0.16)
	xarm.mesh = xm; xarm.position = Vector3(0.4, 7.6, 0.0); xarm.material_override = pmat; _drive_pole.add_child(xarm)
	_drive_stage.add_child(_drive_pole)

	# Woodland Being: 100% STATIC 2.5m grounded horror statue scrolling STRICTLY with the asphalt!
	# (ZERO hopping, ZERO wobbling, ZERO ice-skating sideways — pure dread!)
	var bps := ResourceLoader.load("res://assets/models/entities/woodland_being_hd.glb") as PackedScene
	if bps != null:
		_drive_being = bps.instantiate() as Node3D
		_drive_being.scale = Vector3(1.12, 1.24, 1.12)
		_drive_being.position = Vector3(0.55, 0.0, -90.0)
		_drive_being.rotation = Vector3.ZERO
		_drive_being.visible = false
		for mi in _drive_being.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if m.mesh == null: continue
			for s in range(m.mesh.get_surface_count()):
				var orig := m.get_active_material(s)
				if orig is StandardMaterial3D:
					var dup := (orig as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.roughness = 0.56; dup.clearcoat_enabled = true; dup.clearcoat = 0.45
					dup.clearcoat_roughness = 0.22; dup.rim_enabled = true; dup.rim = 0.38
					m.set_surface_override_material(s, dup)
		_drive_stage.add_child(_drive_being)

	_drive_dof = CameraAttributesPractical.new()
	_drive_dof.dof_blur_far_enabled = false
	_drive_dof.dof_blur_near_enabled = false
	_drive_dof.dof_blur_amount = 0.06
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


func _build_crash_particle_rig() -> void:
	# 1) Guardrail steel scrape shower: 380 bouncing glowing orange-white steel sparks!
	_guardrail_sparks = _make_bouncing_sparks(380, 1.35, Color(1.0, 0.78, 0.34), Color(1.0, 0.34, 0.06), 18.0, Vector2(0.016, 0.24), 28.0)
	_guardrail_sparks.emitting = false
	_drive_stage.add_child(_guardrail_sparks)

	# 2) Transformer electric arc shower: 280 bouncing cyan-white sparks bursting from pole top/hood!
	_pole_arc_sparks = _make_bouncing_sparks(280, 1.15, Color(0.88, 0.96, 1.0), Color(0.35, 0.72, 1.0), 16.0, Vector2(0.020, 0.26), 22.0)
	_pole_arc_sparks.emitting = false
	_drive_stage.add_child(_pole_arc_sparks)

	# 3) Real 3D tumbling shattered laminated windshield glass shards (180 faceted glittering chips!)
	_glass_shards = GPUParticles3D.new()
	_glass_shards.amount = 180
	_glass_shards.lifetime = 2.0
	_glass_shards.one_shot = true
	_glass_shards.explosiveness = 0.92
	_glass_shards.emitting = false
	_glass_shards.visibility_aabb = AABB(Vector3(-25, -5, -25), Vector3(50, 20, 50))
	var gpm := ParticleProcessMaterial.new()
	gpm.direction = Vector3(0.45, 0.45, -1.0)
	gpm.spread = 48.0
	gpm.initial_velocity_min = 6.0
	gpm.initial_velocity_max = 17.0
	gpm.angular_velocity_min = -420.0
	gpm.angular_velocity_max = 420.0
	gpm.gravity = Vector3(0.0, -14.0, 6.0)
	gpm.collision_mode = ParticleProcessMaterial.COLLISION_RIGID
	gpm.collision_bounce = 0.42
	gpm.collision_friction = 0.35
	gpm.scale_min = 0.45
	gpm.scale_max = 1.05
	_glass_shards.process_material = gpm
	var g_mesh := PrismMesh.new(); g_mesh.size = Vector3(0.048, 0.036, 0.008)
	var g_mat := StandardMaterial3D.new()
	g_mat.albedo_color = Color(0.84, 0.94, 1.0, 0.85)
	g_mat.emission_enabled = true; g_mat.emission = Color(0.60, 0.80, 0.96); g_mat.emission_energy_multiplier = 1.8
	g_mat.roughness = 0.05; g_mat.metallic = 0.55; g_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g_mesh.material = g_mat
	_glass_shards.draw_pass_1 = g_mesh
	_drive_stage.add_child(_glass_shards)

	# 4) Mud, gravel, wood splinters & fender debris chunks (220 colliding chunks!)
	_debris_chunks = GPUParticles3D.new()
	_debris_chunks.amount = 220
	_debris_chunks.lifetime = 2.2
	_debris_chunks.one_shot = true
	_debris_chunks.explosiveness = 0.88
	_debris_chunks.emitting = false
	_debris_chunks.visibility_aabb = AABB(Vector3(-25, -5, -25), Vector3(50, 20, 50))
	var dpm := ParticleProcessMaterial.new()
	dpm.direction = Vector3(0.35, 0.55, 0.25)
	dpm.spread = 58.0
	dpm.initial_velocity_min = 5.0
	dpm.initial_velocity_max = 15.0
	dpm.angular_velocity_min = -360.0
	dpm.angular_velocity_max = 360.0
	dpm.gravity = Vector3(0.0, -16.0, 4.0)
	dpm.collision_mode = ParticleProcessMaterial.COLLISION_RIGID
	dpm.collision_bounce = 0.35
	dpm.collision_friction = 0.55
	dpm.scale_min = 0.40
	dpm.scale_max = 1.10
	_debris_chunks.process_material = dpm
	var d_mesh := BoxMesh.new(); d_mesh.size = Vector3(0.055, 0.032, 0.075)
	var d_mat := StandardMaterial3D.new(); d_mat.albedo_color = Color(0.18, 0.16, 0.13); d_mat.roughness = 0.88
	d_mesh.material = d_mat
	_debris_chunks.draw_pass_1 = d_mesh
	_drive_stage.add_child(_debris_chunks)

	# 5) Expanding soft radial dust/steam impact shockwave cloud
	_impact_smoke = GPUParticles3D.new()
	_impact_smoke.amount = 90
	_impact_smoke.lifetime = 2.2
	_impact_smoke.one_shot = true
	_impact_smoke.explosiveness = 0.72
	_impact_smoke.emitting = false
	_impact_smoke.visibility_aabb = AABB(Vector3(-20, -5, -20), Vector3(40, 20, 40))
	var ipm := ParticleProcessMaterial.new()
	ipm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	ipm.emission_sphere_radius = 0.8
	ipm.direction = Vector3(0.4, 0.6, 0.2)
	ipm.spread = 70.0
	ipm.initial_velocity_min = 2.2
	ipm.initial_velocity_max = 7.5
	ipm.damping_min = 2.2; ipm.damping_max = 4.0
	ipm.gravity = Vector3(0.0, 0.8, 3.0)
	ipm.scale_min = 0.9; ipm.scale_max = 2.6
	var sf := Gradient.new()
	sf.colors = PackedColorArray([Color(1,1,1,0.0), Color(0.85,0.86,0.88,0.46), Color(0.7,0.72,0.75,0.0)])
	sf.offsets = PackedFloat32Array([0.0, 0.22, 1.0])
	var sr := GradientTexture1D.new(); sr.gradient = sf; ipm.color_ramp = sr
	_impact_smoke.process_material = ipm
	var iq := QuadMesh.new(); iq.size = Vector2(1.4, 1.4)
	var ig := Gradient.new()
	ig.colors = PackedColorArray([Color(0.88,0.88,0.90,0.40), Color(0.7,0.72,0.76,0.0)])
	var ir := GradientTexture2D.new(); ir.width = 96; ir.height = 96
	ir.fill = GradientTexture2D.FILL_RADIAL; ir.fill_from = Vector2(0.5, 0.5); ir.fill_to = Vector2(0.5, 0.0); ir.gradient = ig
	var im := StandardMaterial3D.new()
	im.albedo_texture = ir; im.vertex_color_use_as_albedo = true
	im.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; im.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	im.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; im.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	iq.material = im; _impact_smoke.draw_pass_1 = iq
	_drive_stage.add_child(_impact_smoke)


static func _make_bouncing_sparks(cnt: int, life: float, c_hot: Color, c_tail: Color, vel_max: float, qsize: Vector2, energy: float) -> GPUParticles3D:
	var gp := GPUParticles3D.new()
	gp.amount = cnt
	gp.lifetime = life
	gp.visibility_aabb = AABB(Vector3(-25, -4, -30), Vector3(50, 18, 60))
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.55, 0.35, 1.0)
	pm.spread = 42.0
	pm.initial_velocity_min = vel_max * 0.35
	pm.initial_velocity_max = vel_max
	pm.gravity = Vector3(0.0, -14.0, 2.0)
	pm.collision_mode = ParticleProcessMaterial.COLLISION_RIGID
	pm.collision_bounce = 0.58
	pm.collision_friction = 0.25
	var ramp_g := Gradient.new()
	ramp_g.colors = PackedColorArray([c_hot, c_tail, Color(c_tail.r, c_tail.g, c_tail.b, 0.0)])
	ramp_g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var ramp_t := GradientTexture1D.new(); ramp_t.gradient = ramp_g; pm.color_ramp = ramp_t
	gp.process_material = pm
	var qm := QuadMesh.new(); qm.size = qsize
	var sg := Gradient.new()
	sg.colors = PackedColorArray([Color(1,1,1,0.0), Color(1,1,1,1.0), Color(1,1,1,0.0)])
	sg.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var st := GradientTexture2D.new(); st.width = 8; st.height = 32; st.fill_from = Vector2(0.5, 0.0); st.fill_to = Vector2(0.5, 1.0); st.gradient = sg
	var m := StandardMaterial3D.new()
	m.albedo_texture = st; m.vertex_color_use_as_albedo = true
	m.emission_enabled = true; m.emission = c_hot; m.emission_energy_multiplier = energy
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qm.material = m; gp.draw_pass_1 = qm
	return gp


static func _make_tire_spray_emitter() -> GPUParticles3D:
	var gp := GPUParticles3D.new()
	gp.amount = 72
	gp.lifetime = 0.50
	gp.visibility_aabb = AABB(Vector3(-3, -2, -2), Vector3(6, 5, 16))
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 0.24, 1.0)
	pm.spread = 20.0
	pm.initial_velocity_min = 4.0
	pm.initial_velocity_max = 9.0
	pm.gravity = Vector3(0.0, -6.5, 0.0)
	pm.scale_min = 0.42; pm.scale_max = 1.10
	var gf := Gradient.new()
	gf.colors = PackedColorArray([Color(1,1,1,0.0), Color(0.80,0.85,0.92,0.11), Color(0.75,0.80,0.88,0.0)])
	gf.offsets = PackedFloat32Array([0.0, 0.22, 1.0])
	var rt := GradientTexture1D.new(); rt.gradient = gf; pm.color_ramp = rt
	gp.process_material = pm
	var qm := QuadMesh.new(); qm.size = Vector2(0.54, 0.54)
	var rg := Gradient.new(); rg.colors = PackedColorArray([Color(1,1,1,0.34), Color(1,1,1,0.0)])
	var rx := GradientTexture2D.new(); rx.width = 64; rx.height = 64
	rx.fill = GradientTexture2D.FILL_RADIAL; rx.fill_from = Vector2(0.5, 0.5); rx.fill_to = Vector2(0.5, 0.0); rx.gradient = rg
	var m := StandardMaterial3D.new()
	m.albedo_texture = rx; m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	qm.material = m; gp.draw_pass_1 = qm
	return gp


func _setup_driving_wheel_pivots(van_inst: Node3D) -> void:
	# Group Tyre + Rim + Brake disc + Wheel cover parts around each of the 4 wheel centers so they ACTUALLY SPIN!
	var corners := [
		{"pos": Vector3(-2.0, 0.355, 0.878), "front": true},
		{"pos": Vector3(-2.0, 0.355, -0.878), "front": true},
		{"pos": Vector3(1.8, 0.355, 0.878), "front": false},
		{"pos": Vector3(1.8, 0.355, -0.878), "front": false},
	]
	var all_mi: Array[MeshInstance3D] = []
	for m in van_inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null: continue
		var nm := String(mi.name).to_lower()
		if ("tyre" in nm or "rim barrel" in nm or "brake disc" in nm or "wheel cover" in nm) and not ("steering" in nm):
			all_mi.append(mi)

	for ci in range(corners.size()):
		var cp: Vector3 = corners[ci]["pos"] as Vector3
		var steer_pv := Node3D.new()
		steer_pv.name = "WheelSteer_%d" % ci
		steer_pv.position = cp
		van_inst.add_child(steer_pv)
		var spin_pv := Node3D.new()
		spin_pv.name = "WheelSpin_%d" % ci
		steer_pv.add_child(spin_pv)
		_drv_tire_pivots.append(spin_pv)
		if bool(corners[ci]["front"]):
			_drv_front_steer_pivots.append(steer_pv)

		for mi in all_mi:
			var a := mi.mesh.get_aabb()
			var c_local := mi.transform * (a.position + a.size * 0.5)
			if c_local.distance_to(cp) < 0.42:
				var xf := mi.transform
				var p := mi.get_parent()
				while p != null and p != van_inst:
					if p is Node3D: xf = (p as Node3D).transform * xf
					p = p.get_parent()
				mi.owner = null
				mi.get_parent().remove_child(mi)
				spin_pv.add_child(mi)
				mi.transform = Transform3D(Basis.IDENTITY, -cp) * xf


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
	if found.is_empty(): pivot.queue_free(); return
	for wn_node in found:
		var xf := wn_node.transform
		var p := wn_node.get_parent()
		while p != null and p != van_inst:
			if p is Node3D: xf = (p as Node3D).transform * xf
			p = p.get_parent()
		wn_node.owner = null; wn_node.get_parent().remove_child(wn_node)
		pivot.add_child(wn_node)
		wn_node.transform = Transform3D(Basis.IDENTITY, -pivot.position) * xf
	_drv_wheel_pivot = pivot


func _setup_driving_wiper_pivots(van_inst: Node3D) -> void:
	# Exact windshield glass rake normal: glazing box size = (0.584, 0.683, 1.681) -> normal = (-0.683, 0.584, 0)!
	var glass_normal := Vector3(-0.683, 0.584, 0.0).normalized()
	var specs := [
		{"name": "WiperPivot_L", "pos": Vector3(-2.200, 1.234, 0.621), "parts": ["Wiper arm", "Wiper rubber blade"]},
		{"name": "WiperPivot_R", "pos": Vector3(-2.219, 1.234, -0.050), "parts": ["Wiper arm_001", "Wiper rubber blade_001"]},
	]
	for spec in specs:
		var pv := Node3D.new()
		pv.name = String(spec["name"])
		pv.position = spec["pos"] as Vector3
		# Orient pivot local +Z along the actual windshield normal so local rotation.z sweeps FLUSH on glass!
		var up_v := Vector3.UP - glass_normal * Vector3.UP.dot(glass_normal)
		up_v = up_v.normalized()
		var right_v := up_v.cross(glass_normal).normalized()
		pv.basis = Basis(right_v, up_v, glass_normal)
		van_inst.add_child(pv)
		var plist: Array = spec["parts"] as Array
		var found: Array[Node3D] = []
		for pn in plist:
			var nd := van_inst.find_child(String(pn), true, false) as Node3D
			if nd != null: found.append(nd)
		if found.is_empty(): pv.queue_free(); continue
		for wn_node in found:
			var xf := wn_node.transform
			var p := wn_node.get_parent()
			while p != null and p != van_inst:
				if p is Node3D: xf = (p as Node3D).transform * xf
				p = p.get_parent()
			wn_node.owner = null; wn_node.get_parent().remove_child(wn_node)
			pv.add_child(wn_node)
			wn_node.transform = Transform3D(pv.basis.inverse(), Vector3.ZERO) * (Transform3D(Basis.IDENTITY, -pv.position) * xf)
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

	var steam := GPUParticles3D.new()
	steam.amount = 52; steam.lifetime = 3.2; steam.position = Vector3(-2.65, 1.02, 0.08)
	var spm := ParticleProcessMaterial.new()
	spm.direction = Vector3(0.08, 1.0, 0.12); spm.spread = 24.0
	spm.initial_velocity_min = 0.45; spm.initial_velocity_max = 1.15
	spm.gravity = Vector3(-0.28, 0.35, 0.20); spm.scale_min = 0.50; spm.scale_max = 1.35
	var s_fade := Gradient.new()
	s_fade.colors = PackedColorArray([Color(1,1,1,0.0), Color(1,1,1,0.42), Color(1,1,1,0.18), Color(1,1,1,0.0)])
	s_fade.offsets = PackedFloat32Array([0.0, 0.18, 0.58, 1.0])
	var s_ramp := GradientTexture1D.new(); s_ramp.gradient = s_fade; spm.color_ramp = s_ramp
	steam.process_material = spm
	var s_quad := QuadMesh.new(); s_quad.size = Vector2(1.05, 1.05)
	var s_grad := Gradient.new()
	s_grad.colors = PackedColorArray([Color(0.84,0.86,0.90,0.34), Color(0.76,0.78,0.84,0.14), Color(0.72,0.74,0.80,0.0)])
	s_grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var s_rad := GradientTexture2D.new(); s_rad.width = 128; s_rad.height = 128
	s_rad.fill = GradientTexture2D.FILL_RADIAL; s_rad.fill_from = Vector2(0.5, 0.5); s_rad.fill_to = Vector2(0.5, 0.0); s_rad.gradient = s_grad
	var s_mat := StandardMaterial3D.new()
	s_mat.albedo_texture = s_rad; s_mat.vertex_color_use_as_albedo = true
	s_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; s_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; s_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	s_quad.material = s_mat; steam.draw_pass_1 = s_quad
	_wreck_fx_root.add_child(steam)

	var sparks := _make_bouncing_sparks(32, 0.55, Color(0.86, 0.95, 1.0), Color(0.45, 0.78, 1.0), 5.6, Vector2(0.012, 0.12), 4.5)
	sparks.position = Vector3(-2.45, 1.00, 0.16)
	_wreck_fx_root.add_child(sparks)


static func _make_rain_particles(cnt: int, extents: Vector3, vel: Vector3) -> GPUParticles3D:
	var gp := GPUParticles3D.new()
	gp.amount = cnt; gp.lifetime = 0.85; gp.preprocess = 0.5
	gp.visibility_aabb = AABB(-extents * 1.5, extents * 3.0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents * 0.5
	pm.direction = vel.normalized(); pm.spread = 4.0
	pm.initial_velocity_min = vel.length() * 0.85; pm.initial_velocity_max = vel.length() * 1.15
	pm.gravity = Vector3.ZERO
	gp.process_material = pm
	var qm := QuadMesh.new(); qm.size = Vector2(0.008, 0.42)
	var r_grad := Gradient.new()
	r_grad.colors = PackedColorArray([Color(1,1,1,0.0), Color(0.82,0.90,1.0,0.48), Color(1,1,1,0.0)])
	r_grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var r_tex := GradientTexture2D.new(); r_tex.width = 8; r_tex.height = 64
	r_tex.fill_from = Vector2(0.5, 0.0); r_tex.fill_to = Vector2(0.5, 1.0); r_tex.gradient = r_grad
	var m := StandardMaterial3D.new()
	m.albedo_texture = r_tex; m.albedo_color = Color(0.78, 0.86, 0.96, 0.34)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 2.8; m.distance_fade_max_distance = 5.2
	qm.material = m; gp.draw_pass_1 = qm
	return gp


func _destroy_driving_stage() -> void:
	if _drive_stage != null and is_instance_valid(_drive_stage):
		_drive_stage.queue_free()
	_drive_stage = null; _drive_van = null; _drive_cam = null; _drive_dof = null
	_drv_miller_skel = null; _drv_pass_holder = null; _drv_wheel_pivot = null
	_drv_wiper_l = null; _drv_wiper_r = null; _drive_rain = null; _road_shader_mat = null
	_drv_tire_pivots.clear(); _drv_front_steer_pivots.clear(); _spray_emitters.clear()
	_guardrail_sparks = null; _glass_shards = null; _debris_chunks = null
	_pole_arc_sparks = null; _impact_smoke = null; _drive_pole = null; _drive_props.clear()
	if _player != null and _player.camera != null: _player.camera.current = true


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
	var wiper_phase: float = 0.5 + 0.5 * sin(escape_timer_sec * 4.2)
	if _flash_rect != null:
		_flash_rect.color.a = lerpf(_flash_rect.color.a, 0.0, minf(1.0, delta * 12.0))

	if _shot_idx <= 2 and _drive_stage != null:
		# Real 2D rigid-body vehicle kinematics & braking/guardrail physics!
		var steer_norm: float = sin(escape_timer_sec * 1.15) * 0.10
		var panic_norm: float = 0.0
		var look_yaw: float = sin(escape_timer_sec * 0.7) * 5.0
		var brake_cmd: float = 0.0

		if _shot_idx == 2:
			_crash_phase_t += delta
			if raw_u >= 0.36 and raw_u < 0.56:
				# Driver sees static entity ahead -> slams brakes & yanks wheel hard left!
				var pu := clampf((raw_u - 0.36) / 0.14, 0.0, 1.0)
				panic_norm = pu
				steer_norm = lerpf(0.0, -1.0, pu * pu)
				brake_cmd = pu
				look_yaw = lerpf(4.0, -3.0, pu)
			elif raw_u >= 0.56:
				panic_norm = 1.0
				steer_norm = -1.0
				brake_cmd = 1.0

		# Integrate vehicle rigid-body dynamics strictly with delta!
		if _shot_idx == 2 and raw_u >= 0.50:
			_phys_fwd_spd = maxf(6.0, _phys_fwd_spd - (13.5 * brake_cmd) * delta)
			var lat_acc := steer_norm * 14.5 * clampf(_phys_fwd_spd / 20.0, 0.4, 1.0)
			_phys_vx += lat_acc * delta
			_phys_x += _phys_vx * delta
			_phys_yaw_rate = lerpf(_phys_yaw_rate, steer_norm * -0.95, delta * 4.5)
			_phys_yaw += _phys_yaw_rate * delta
			_phys_pitch = lerpf(_phys_pitch, 0.042 * brake_cmd, delta * 7.5)
			_phys_roll = lerpf(_phys_roll, clampf(-steer_norm * 0.09, -0.10, 0.10), delta * 6.0)

			# Left guardrail collision impulse at x = -3.45 (truck body scrapes steel rail cleanly!)
			if _phys_x <= -3.45 and not _guardrail_hit:
				_guardrail_hit = true
				_phys_x = -3.45
				_phys_vx = absf(_phys_vx) * 0.35
				_phys_yaw_rate = -0.35
				_phys_fwd_spd *= 0.80
				_phys_roll = -0.11
				if _audio != null:
					_audio.play_world_sfx_3d("land_heavy", _crash_origin, 6.0)
			if _guardrail_hit and _phys_x <= -3.40:
				_phys_x = -3.45
				# Continuous grinding spark shower erupting straight off the scraping left fender!
				var scrape_pos := _drive_van.global_position + Vector3(-1.05, 0.62, -1.95)
				if _guardrail_sparks != null:
					_guardrail_sparks.global_position = scrape_pos
					_guardrail_sparks.emitting = true
				if _drive_scrape_lt != null:
					_drive_scrape_lt.light_energy = 12.0 + sin(escape_timer_sec * 60.0) * 5.0

			# Pole slam trigger (0.68) -> full N-particle burst right after guardrail spark grind!
			if raw_u >= 0.68 and not _pole_hit:
				_pole_hit = true
				_phys_fwd_spd *= 0.35
				_phys_pitch = 0.058
				_phys_roll = -0.14
				if _drive_pole != null:
					_drive_pole.visible = true
					_drive_pole.position = Vector3(-4.7, 0.0, -2.5)
					_drive_pole.rotation = Vector3(0.08, 0.0, 0.32)
				var impact_w := _drive_van.global_position + Vector3(-0.9, 1.35, -2.65)
				if _pole_arc_sparks != null:
					_pole_arc_sparks.global_position = impact_w + Vector3(0.0, 0.8, 0.0)
					_pole_arc_sparks.restart(); _pole_arc_sparks.emitting = true
				if _glass_shards != null:
					_glass_shards.global_position = _drive_van.global_position + Vector3(0.0, 1.55, -2.1)
					_glass_shards.restart(); _glass_shards.emitting = true
				if _debris_chunks != null:
					_debris_chunks.global_position = impact_w
					_debris_chunks.restart(); _debris_chunks.emitting = true
				if _impact_smoke != null:
					_impact_smoke.global_position = impact_w
					_impact_smoke.restart(); _impact_smoke.emitting = true
				if _drive_flash != null: _drive_flash.light_energy = 34.0
				if _flash_rect != null: _flash_rect.color = Color(0.76, 0.90, 1.0, 0.58)
				impact_aberration = 0.015
		else:
			_phys_fwd_spd = ROAD_SPEED_MPS
			_phys_pitch = lerpf(_phys_pitch, sin(_drive_z_accum * 0.5) * 0.008, delta * 6.0)
			_phys_roll = lerpf(_phys_roll, steer_norm * -0.04, delta * 6.0)

		var spd: float = _phys_fwd_spd
		_drive_z_accum += spd * delta
		_wheel_spin_rad += (spd / WHEEL_RADIUS) * delta
		var uv_step: float = spd * delta * (ROAD_TEX_REPEAT_Z / LOOP_LEN_M)
		_road_scroll_v -= uv_step
		if _road_shader_mat != null:
			_road_shader_mat.set_shader_parameter("scroll_v", _road_scroll_v)
			_road_shader_mat.set_shader_parameter("time_sec", escape_timer_sec)
		if _shoulder_mat != null:
			_shoulder_mat.uv1_offset.y -= uv_step * 0.9

		# Scroll highway props AND grounded entity/pole STRICTLY at exact road speed (ZERO ice-skating/hopping!)
		for pr in _drive_props:
			pr.position.z += spd * delta
			if pr.position.z > LOOP_LEN_M * 0.5: pr.position.z -= LOOP_LEN_M
		if _drive_being != null and _drive_being.visible:
			_drive_being.position.z += spd * delta
		if _drive_pole != null and _drive_pole.visible and not _pole_hit:
			_drive_pole.position.z += spd * delta

		# Spin all 4 wheels physically forward & turn front wheels with steering!
		for wp in _drv_tire_pivots:
			wp.rotation.z = _wheel_spin_rad
		for sp in _drv_front_steer_pivots:
			sp.rotation.y = steer_norm * -0.45

		# Driver rig & steering wheel sync
		if _drv_miller_skel != null:
			SkeletonPoseController.update_driving_rig(_drv_miller_skel, escape_timer_sec, steer_norm, look_yaw, panic_norm)
		if _drv_wheel_pivot != null:
			_drv_wheel_pivot.rotation.x = steer_norm * 0.65

		# Flush windshield-normal wiper sweep!
		var w_ang := -0.18 + (wiper_phase - 0.5) * 0.92
		if _drv_wiper_l != null: _drv_wiper_l.rotation.z = w_ang
		if _drv_wiper_r != null: _drv_wiper_r.rotation.z = w_ang

		if _drive_van != null:
			var road_vib := sin(_drive_z_accum * 0.85) * 0.020 + sin(_drive_z_accum * 2.3) * 0.008
			_drive_van.position = Vector3(_phys_x, road_vib, 0.0)
			_drive_van.rotation = Vector3(_phys_pitch, _phys_yaw, _phys_roll)

		if _drive_strobe_a != null and _drive_strobe_b != null:
			var st_pulse := sin(escape_timer_sec * 8.4)
			_drive_strobe_a.light_energy = 5.4 if st_pulse > 0.0 else 0.35
			_drive_strobe_b.light_energy = 4.8 if st_pulse <= 0.0 else 0.35

		if _shot_idx == 0:
			if _drive_dof != null:
				_drive_dof.dof_blur_near_enabled = false
				_drive_dof.dof_blur_far_enabled = true
				_drive_dof.dof_blur_far_distance = 42.0
				_drive_dof.dof_blur_far_transition = 28.0
			_drive_cam.fov = lerpf(44.0, 40.0, u)
			# Elevated cleanly above guardrail so spinning wet tires & rooster-tail spray stay crisp!
			_drive_cam.global_position = _drive_stage.global_position + Vector3(lerpf(8.4, 7.6, u), lerpf(2.05, 2.35, u), lerpf(9.0, 2.0, u))
			_drive_cam.look_at(_drive_van.global_position + Vector3(-0.1, 1.25, -0.4), Vector3.UP)
			_drive_cam.rotation.z = 0.0
			_fade_rect.color.a = clampf(1.0 - (_shot_t / 0.9), 0.0, 1.0)
		elif _shot_idx == 1:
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
			glass_rain_amt = clampf(pan_s * 0.95, 0.16, 0.65)
			_fade_rect.color.a = 0.0
		elif _shot_idx == 2:
			if _drv_pass_holder != null: _drv_pass_holder.visible = true
			if raw_u < 0.36:
				# Cut A: Clear windshield spotting MOTIONLESS grounded creature rushing toward truck at 26 m/s!
				if _drive_panic_lt != null: _drive_panic_lt.light_energy = 0.0
				_drive_cam.fov = lerpf(56.0, 46.0, raw_u / 0.36)
				_drive_cam.global_position = _drive_van.global_position + Vector3(0.0, 1.42, -2.08)
				_drive_cam.look_at(_drive_van.global_position + Vector3(-0.15, 1.28, -16.0), Vector3.UP)
				_drive_cam.rotation.z = 0.0
				glass_rain_amt = 0.55
				_fade_rect.color.a = 0.0
			elif raw_u < 0.56:
				# Cut B: Tight over-the-wheel panic yank!
				if not _screech_sfx_fired:
					_screech_sfx_fired = true
					if _sfx_crash_player != null and _sfx_crash_player.stream != null:
						_sfx_crash_player.play()
				var cu := (raw_u - 0.36) / 0.20
				if _drive_panic_lt != null: _drive_panic_lt.light_energy = lerpf(0.30, 0.85, cu)
				_drive_cam.fov = lerpf(50.0, 42.0, cu)
				var jitter := Vector3(sin(escape_timer_sec * 52.0), cos(escape_timer_sec * 47.0), 0.0) * 0.022 * cu
				_drive_cam.global_position = _drive_van.global_position + Vector3(0.28, 1.42, -1.62) + jitter
				_drive_cam.look_at(_drive_van.global_position + Vector3(-0.48, 1.30, -1.48), Vector3.UP)
				_drive_cam.rotation.z = -0.09 * cu
				_fade_rect.color.a = 0.0
			else:
				# Cut C: CLEAN UNOBSTRUCTED EXTERIOR 3/4 FRONT TRACKING CAMERA watching the entire
				# truck fishtail, grind sparks down the steel guardrail, smash the pole, and explode N-particles!
				if _drive_panic_lt != null: _drive_panic_lt.light_energy = 0.0
				var iu := clampf((raw_u - 0.56) / 0.20, 0.0, 1.0)
				var shake := Vector3(sin(escape_timer_sec * 62.0), cos(escape_timer_sec * 68.0), 0.0) * (0.04 + 0.12 * (1.0 if _guardrail_hit else 0.0))
				_drive_cam.fov = lerpf(48.0, 56.0, iu)
				_drive_cam.global_position = _drive_stage.global_position + Vector3(lerpf(3.2, 2.8, iu), lerpf(1.65, 1.95, iu), lerpf(-7.8, -6.2, iu)) + shake
				_drive_cam.look_at(_drive_van.global_position + Vector3(-0.5, 1.10, -1.5), Vector3.UP)
				_drive_cam.rotation.z = iu * 0.14
				if raw_u >= 0.72 and not _tinnitus_sfx_fired:
					_tinnitus_sfx_fired = true
					if _sfx_tinnitus_player != null and _sfx_tinnitus_player.stream != null:
						_sfx_tinnitus_player.play()
				_fade_rect.color.a = 1.0 if raw_u > 0.78 else 0.0
	else:
		if _drive_stage != null: _destroy_driving_stage()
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
				_player.camera_pivot.look_at(windshield_p.lerp(miller_p, clampf(u * 1.45, 0.0, 1.0)), Vector3.UP)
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
		if _shot_idx >= SHOT_DURS.size(): force_complete_immediately()
		else: _enter_shot(_shot_idx)


func _enter_shot(idx: int) -> void:
	_shot_idx = idx
	_shot_t = 0.0
	stage = idx
	if idx == 2:
		# Reset crash rigid-body physics cleanly & place grounded motionless entity 88m down the lane!
		_phys_x = 1.6; _phys_vx = 0.0; _phys_fwd_spd = ROAD_SPEED_MPS
		_phys_yaw = 0.0; _phys_yaw_rate = 0.0; _phys_pitch = 0.0; _phys_roll = 0.0
		_guardrail_hit = false; _pole_hit = false; _crash_phase_t = 0.0
		if _drive_being != null:
			_drive_being.visible = true
			_drive_being.position = Vector3(0.45, 0.0, -88.0)
			_drive_being.rotation = Vector3.ZERO
		if _drive_pole != null:
			_drive_pole.visible = true
			_drive_pole.position = Vector3(-5.15, 0.0, -96.0)
			_drive_pole.rotation = Vector3.ZERO
		if _guardrail_sparks != null: _guardrail_sparks.emitting = false
		if _drive_scrape_lt != null: _drive_scrape_lt.light_energy = 0.0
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
		if idx in [1, 4, 5]: _audio.play_world_sfx_3d("radio_squelch", _crash_origin, -5.0)
		elif idx == 3: _audio.play_voice_tag("gasp", -2.0, 0.90)


func _locate_live_van_nodes() -> void:
	var tree_root := get_tree().get_root()
	if tree_root != null: _van_node = tree_root.find_child("WreckedCargoVan", true, false) as Node3D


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

	var fx_rect := ColorRect.new()
	fx_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := ResourceLoader.load("res://shaders/windshield_rain.gdshader") as Shader
	_screen_fx_mat = ShaderMaterial.new(); _screen_fx_mat.shader = sh
	fx_rect.material = _screen_fx_mat
	root.add_child(fx_rect)

	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.color = Color(0.80, 0.92, 1.0, 0.0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_flash_rect)

	_lid_top = ColorRect.new()
	_lid_top.anchor_left = 0.0; _lid_top.anchor_right = 1.0; _lid_top.anchor_top = 0.0; _lid_top.anchor_bottom = 0.0
	_lid_top.color = Color(0.0, 0.0, 0.0, 0.98); _lid_top.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(_lid_top)

	_lid_bot = ColorRect.new()
	_lid_bot.anchor_left = 0.0; _lid_bot.anchor_right = 1.0; _lid_bot.anchor_top = 1.0; _lid_bot.anchor_bottom = 1.0
	_lid_bot.color = Color(0.0, 0.0, 0.0, 0.98); _lid_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(_lid_bot)

	_bar_top = ColorRect.new()
	_bar_top.anchor_left = 0.0; _bar_top.anchor_right = 1.0; _bar_top.anchor_top = 0.0; _bar_top.anchor_bottom = 0.115
	_bar_top.color = Color(0.0, 0.0, 0.0, 1.0); _bar_top.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(_bar_top)

	_bar_bot = ColorRect.new()
	_bar_bot.anchor_left = 0.0; _bar_bot.anchor_right = 1.0; _bar_bot.anchor_top = 0.885; _bar_bot.anchor_bottom = 1.0
	_bar_bot.color = Color(0.0, 0.0, 0.0, 1.0); _bar_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(_bar_bot)

	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0.0, 0.0, 0.0, 1.0); _fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(_fade_rect)

	var title_wrap := CenterContainer.new()
	title_wrap.anchor_left = 0.1; title_wrap.anchor_right = 0.9; title_wrap.anchor_top = 0.18; title_wrap.anchor_bottom = 0.36
	title_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(title_wrap)

	_title_box = VBoxContainer.new(); _title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_title_box.add_theme_constant_override("separation", 4); _title_box.visible = false; title_wrap.add_child(_title_box)

	var main_lbl := Label.new(); main_lbl.text = "DEAD RECKONING"; main_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(main_lbl, DetourUITheme.FONT_HEADER, 46, Color(0.93, 0.94, 0.92)); _title_box.add_child(main_lbl)

	var sub_tag := Label.new(); sub_tag.text = "SQUAD HAMMER-1 · SOLE SURVIVOR"; sub_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(sub_tag, DetourUITheme.FONT_MONO, 12, Color(0.80, 0.42, 0.34)); _title_box.add_child(sub_tag)

	var sub_wrap := CenterContainer.new()
	sub_wrap.anchor_left = 0.12; sub_wrap.anchor_right = 0.88; sub_wrap.anchor_top = 0.74; sub_wrap.anchor_bottom = 0.87
	sub_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(sub_wrap)

	_subtitle_box = PanelContainer.new(); _subtitle_box.custom_minimum_size = Vector2(560, 0)
	_subtitle_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subtitle_box.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.015, 0.018, 0.022, 0.78), Color(0.42, 0.46, 0.48, 0.28), 18, 10))
	sub_wrap.add_child(_subtitle_box)

	var rvb := VBoxContainer.new(); rvb.add_theme_constant_override("separation", 3); _subtitle_box.add_child(rvb)
	_speaker_lbl = Label.new(); _speaker_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(_speaker_lbl, DetourUITheme.FONT_TECH, 11, DetourUITheme.C_FINE_GREEN); rvb.add_child(_speaker_lbl)
	_sub_lbl = Label.new(); _sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _sub_lbl.custom_minimum_size = Vector2(600, 0)
	DetourUITheme.style_label(_sub_lbl, DetourUITheme.FONT_MONO, 14, DetourUITheme.C_BONE); rvb.add_child(_sub_lbl)

	_skip_lbl = Label.new(); _skip_lbl.text = "[SPACE / ESC] SKIP"
	_skip_lbl.anchor_left = 0.78; _skip_lbl.anchor_right = 0.98; _skip_lbl.anchor_top = 0.91; _skip_lbl.anchor_bottom = 0.98
	_skip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; _skip_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(_skip_lbl, DetourUITheme.FONT_TECH, 11, Color(0.62, 0.65, 0.67, 0.75)); root.add_child(_skip_lbl)
