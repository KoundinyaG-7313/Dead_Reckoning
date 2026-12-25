class_name ColdOpenSequence
extends CanvasLayer

signal cold_open_finished(escape_seconds: float, final_health: float)

enum Stage {
	SHOT_RADIO_BLACKOUT,
	SHOT_WAKE_CAB,
	SHOT_WRECK_EXTERIOR,
	SHOT_FALLEN_BAY,
	SHOT_HEADLIGHT_CONTACT,
	SHOT_TITLE_HANDOFF,
	CUTOFF_DONE,
}

# Completely redesigned 6-shot horror cold open (~32.0s) set 100% inside the REAL Km 0 world:
# 0) Pitch-black live VHF radio & convoy telemetry (148.42 MHz, waveform, speed 58->0 MPH,
#    screech + crunch + SIGNAL LOST + tinnitus — zero stiff mannequins or fake floating roads!).
# 1) Eyelid blink wake-up inside the real stamped-steel OD-green cab beside slumped dead Miller.
# 2) Low exterior rain-drenched glide along HAMMER-1, glowing flare, radiator steam & arc sparks.
# 3) Slow dolly straight through the open rear barn doors past crates, VHF rig, rifle & fallen crew.
# 4) Blazing high-beams looking FORWARD down the real misty highway: Woodland Being stands motionless
#    ahead at the edge of the cones -> headlights flicker dark -> gone.
# 5) Title payoff (DEAD RECKONING) & seamless crane handoff to the sole survivor.
const SHOT_DURS: Array[float] = [6.4, 5.8, 5.2, 5.2, 4.4, 5.0]

var stage: int = Stage.SHOT_RADIO_BLACKOUT
var escape_timer_sec: float = 0.0
var is_active: bool = true

var _player: ThirdPersonPlayer
var _inventory: SurvivalInventory
var _delta_store: ChunkDeltaStore
var _audio: WorldAudioController
var _crash_origin: Vector3 = Vector3.ZERO
var _exit_world_pos: Vector3 = Vector3.ZERO
var _van_node: Node3D = null
var _van_headlights: Array[SpotLight3D] = []
var _van_headlight_base: Array[float] = []
var _orig_graphics_quality: String = "high"

# Post-crash live atmosphere FX & temporary Shot 4 distant scare entity
var _wreck_fx_root: Node3D = null
var _wreck_rain: GPUParticles3D = null
var _scare_entity: Node3D = null
var _scare_vanished: bool = false

# Synthesized crash / tinnitus audio
var _sfx_crash_player: AudioStreamPlayer = null
var _sfx_tinnitus_player: AudioStreamPlayer = null
var _crash_sfx_fired: bool = false
var _tinnitus_sfx_fired: bool = false
var _storm_swelled: bool = false

var _shot_idx: int = 0
var _shot_t: float = 0.0
var _orig_fov: float = 68.0

# UI nodes
var _screen_fx_mat: ShaderMaterial = null
var _telemetry_root: Control = null
var _wave_ctrl: _RadioWaveControl = null
var _tel_header: Label = null
var _tel_speed: Label = null
var _tel_status: Label = null
var _lid_top: ColorRect = null
var _lid_bot: ColorRect = null
var _bar_top: ColorRect = null
var _bar_bot: ColorRect = null
var _fade_rect: ColorRect = null
var _title_box: VBoxContainer = null
var _subtitle_box: PanelContainer = null
var _speaker_lbl: Label = null
var _sub_lbl: Label = null
var _skip_lbl: Label = null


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
	_boost_cutscene_lighting()
	_build_wreck_fx()
	_build_scare_entity()

	if _player != null:
		_player.controls_locked = true
		_player.visible = true
		_player.global_position = _get_van_exit_pos()
		if _player.camera != null:
			_orig_fov = _player.camera.fov
			_player.camera.current = true
		if _player.spring_arm != null:
			_player.spring_arm.position = Vector3.ZERO
			_player.spring_arm.spring_length = 0.0
		if _player.rig != null:
			_player.rig.set_first_person_mode(false)
			_player.rig.play_locomotion(0.0, true, false, false, 0.0, true)

	if _audio != null:
		_audio.force_sheltered = true

	_enter_shot(0)


func force_complete_immediately() -> void:
	is_active = false
	stage = Stage.CUTOFF_DONE
	_restore_headlights()
	if _scare_entity != null and is_instance_valid(_scare_entity):
		_scare_entity.queue_free()
		_scare_entity = null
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


func _boost_cutscene_lighting() -> void:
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
			we.environment.glow_bloom = 0.05


func _build_crash_audio() -> void:
	_sfx_crash_player = AudioStreamPlayer.new()
	var s1 := ResourceLoader.load("res://assets/audio/sfx/crash/tire_screech_crash.wav")
	if s1 is AudioStream:
		_sfx_crash_player.stream = s1 as AudioStream
		_sfx_crash_player.volume_db = 2.5
	add_child(_sfx_crash_player)

	_sfx_tinnitus_player = AudioStreamPlayer.new()
	var s2 := ResourceLoader.load("res://assets/audio/sfx/crash/tinnitus_ring.wav")
	if s2 is AudioStream:
		_sfx_tinnitus_player.stream = s2 as AudioStream
		_sfx_tinnitus_player.volume_db = -3.0
	add_child(_sfx_tinnitus_player)


func _build_wreck_fx() -> void:
	if _van_node == null or not is_instance_valid(_van_node):
		return
	_wreck_fx_root = Node3D.new()
	_wreck_fx_root.name = "CutsceneWreckFX"
	_van_node.add_child(_wreck_fx_root)

	# Delicate soft night storm rain (hidden inside closed cargo bay dolly Shot 3)
	_wreck_rain = _make_rain_particles(900, Vector3(16.0, 10.0, 18.0), Vector3(-1.2, -16.0, 2.2))
	_wreck_rain.position = Vector3(-2.0, 4.8, 0.0)
	_wreck_fx_root.add_child(_wreck_rain)

	# Rising soft wispy radiator steam off crushed front hood
	var steam := GPUParticles3D.new()
	steam.amount = 48; steam.lifetime = 3.2; steam.position = Vector3(-2.65, 1.02, 0.08)
	var spm := ParticleProcessMaterial.new()
	spm.direction = Vector3(0.08, 1.0, 0.12); spm.spread = 24.0
	spm.initial_velocity_min = 0.45; spm.initial_velocity_max = 1.15
	spm.gravity = Vector3(-0.28, 0.35, 0.20); spm.scale_min = 0.50; spm.scale_max = 1.35
	var s_fade := Gradient.new()
	s_fade.colors = PackedColorArray([Color(1,1,1,0.0), Color(1,1,1,0.36), Color(1,1,1,0.16), Color(1,1,1,0.0)])
	s_fade.offsets = PackedFloat32Array([0.0, 0.18, 0.58, 1.0])
	var s_ramp := GradientTexture1D.new(); s_ramp.gradient = s_fade; spm.color_ramp = s_ramp
	steam.process_material = spm
	var s_quad := QuadMesh.new(); s_quad.size = Vector2(1.05, 1.05)
	var s_grad := Gradient.new()
	s_grad.colors = PackedColorArray([Color(0.84,0.86,0.90,0.32), Color(0.76,0.78,0.84,0.12), Color(0.72,0.74,0.80,0.0)])
	s_grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var s_rad := GradientTexture2D.new(); s_rad.width = 128; s_rad.height = 128
	s_rad.fill = GradientTexture2D.FILL_RADIAL; s_rad.fill_from = Vector2(0.5, 0.5); s_rad.fill_to = Vector2(0.5, 0.0); s_rad.gradient = s_grad
	var s_mat := StandardMaterial3D.new()
	s_mat.albedo_texture = s_rad; s_mat.vertex_color_use_as_albedo = true
	s_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; s_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; s_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	s_quad.material = s_mat; steam.draw_pass_1 = s_quad
	_wreck_fx_root.add_child(steam)

	# Crisp fine blue-white electric arc sparks off the downed power line on the hood
	var sparks := GPUParticles3D.new()
	sparks.amount = 36; sparks.lifetime = 0.60; sparks.position = Vector3(-2.45, 1.00, 0.16)
	var spk_pm := ParticleProcessMaterial.new()
	spk_pm.direction = Vector3(0.2, 1.0, 0.0); spk_pm.spread = 68.0
	spk_pm.initial_velocity_min = 2.2; spk_pm.initial_velocity_max = 5.8
	spk_pm.gravity = Vector3(0.0, -9.8, 0.0)
	var spk_ramp_g := Gradient.new()
	spk_ramp_g.colors = PackedColorArray([Color(0.92,0.97,1.0,1.0), Color(0.52,0.82,1.0,0.6), Color(0.35,0.68,1.0,0.0)])
	spk_ramp_g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var spk_rt := GradientTexture1D.new(); spk_rt.gradient = spk_ramp_g; spk_pm.color_ramp = spk_rt
	sparks.process_material = spk_pm
	var spk_q := QuadMesh.new(); spk_q.size = Vector2(0.012, 0.12)
	var spk_g := Gradient.new()
	spk_g.colors = PackedColorArray([Color(1,1,1,0.0), Color(1,1,1,1.0), Color(1,1,1,0.0)])
	spk_g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var spk_tex := GradientTexture2D.new(); spk_tex.width = 8; spk_tex.height = 32
	spk_tex.fill_from = Vector2(0.5, 0.0); spk_tex.fill_to = Vector2(0.5, 1.0); spk_tex.gradient = spk_g
	var spk_m := StandardMaterial3D.new()
	spk_m.albedo_texture = spk_tex; spk_m.vertex_color_use_as_albedo = true
	spk_m.emission_enabled = true; spk_m.emission = Color(0.76, 0.92, 1.0); spk_m.emission_energy_multiplier = 6.0
	spk_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; spk_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spk_m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	spk_q.material = spk_m; sparks.draw_pass_1 = spk_q
	_wreck_fx_root.add_child(sparks)


func _build_scare_entity() -> void:
	# Motionless 2K PBR Woodland Being standing STRAIGHT AHEAD of the truck's real headlights on Shot 4!
	if _van_node == null or not is_instance_valid(_van_node):
		return
	var bps := ResourceLoader.load("res://assets/models/entities/woodland_being_hd.glb") as PackedScene
	if bps == null:
		return
	_scare_entity = bps.instantiate() as Node3D
	_scare_entity.name = "CutsceneHeadlightContact"
	_scare_entity.scale = Vector3(1.12, 1.24, 1.12)
	_scare_entity.visible = false
	for mi in _scare_entity.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		for s in range(m.mesh.get_surface_count()):
			var orig := m.get_active_material(s)
			if orig is StandardMaterial3D:
				var dup := (orig as StandardMaterial3D).duplicate() as StandardMaterial3D
				dup.roughness = 0.54; dup.clearcoat_enabled = true; dup.clearcoat = 0.45
				dup.clearcoat_roughness = 0.22; dup.rim_enabled = true; dup.rim = 0.36
				m.set_surface_override_material(s, dup)
	var parent_n := _van_node.get_parent()
	if parent_n == null:
		_scare_entity.queue_free(); _scare_entity = null; return
	parent_n.add_child(_scare_entity)
	# Keep creature inside Kilometer0_CrashSite's flat graded apron (guaranteed flat dy≈0 across all
	# world seeds from -8m to -14m along the truck axis) so hills/crests never float or hide it.
	var local_spot := Vector3(-13.5, 0.0, 0.45)
	var base_global := _van_node.to_global(local_spot)
	var ref_y: float = base_global.y
	var ss := _van_node.get_world_3d().direct_space_state
	if ss != null:
		var q := PhysicsRayQueryParameters3D.create(base_global + Vector3(0.0, 1.2, 0.0), base_global - Vector3(0.0, 1.6, 0.0))
		q.exclude = []
		var hit := ss.intersect_ray(q)
		if not hit.is_empty():
			var hit_y: float = (hit["position"] as Vector3).y
			base_global.y = clampf(hit_y, ref_y - 0.35, ref_y + 0.35)
	_scare_entity.global_position = base_global
	var face_target := _van_node.to_global(Vector3(-2.0, 0.0, 0.0))
	face_target.y = base_global.y
	if base_global.distance_squared_to(face_target) > 0.04:
		_scare_entity.look_at(face_target, Vector3.UP)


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
	r_grad.colors = PackedColorArray([Color(1,1,1,0.0), Color(0.82,0.90,1.0,0.46), Color(1,1,1,0.0)])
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


func _restore_headlights() -> void:
	for i in range(_van_headlights.size()):
		if is_instance_valid(_van_headlights[i]):
			_van_headlights[i].light_energy = _van_headlight_base[i]


func _set_headlights_mult(mult: float) -> void:
	for i in range(_van_headlights.size()):
		if is_instance_valid(_van_headlights[i]):
			_van_headlights[i].light_energy = _van_headlight_base[i] * mult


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

	if _wreck_rain != null and is_instance_valid(_wreck_rain):
		_wreck_rain.visible = (_shot_idx != 3 and _shot_idx != 0)

	if _shot_idx == 0:
		# Pitch-black live VHF radio & telemetry crash (maximum dread, zero stiff mannequins!)
		_fade_rect.color.a = 1.0
		if _telemetry_root != null: _telemetry_root.visible = true
		if _lid_top != null: _lid_top.anchor_bottom = 0.0; _lid_bot.anchor_top = 1.0
		var impacted: bool = _shot_t >= 3.55
		if _shot_t >= 2.50 and not _crash_sfx_fired:
			_crash_sfx_fired = true
			if _sfx_crash_player != null and _sfx_crash_player.stream != null:
				_sfx_crash_player.play()
		if impacted and not _tinnitus_sfx_fired:
			_tinnitus_sfx_fired = true
			if _sfx_tinnitus_player != null and _sfx_tinnitus_player.stream != null:
				_sfx_tinnitus_player.play()

		var spd_mph: int = 58
		if _shot_t >= 2.50 and _shot_t < 3.55:
			spd_mph = int(lerpf(58.0, 31.0, (_shot_t - 2.50) / 1.05))
		elif impacted:
			spd_mph = 0

		if _tel_speed != null:
			_tel_speed.text = "SPD  %02d MPH   ·   HDG  314° NW" % spd_mph
			_tel_speed.modulate = Color(1.0, 0.30, 0.24) if impacted else Color(0.54, 0.88, 0.68)
		if _tel_status != null:
			if impacted:
				_tel_status.text = "CARRIER LOST  //  IMPACT EVENT DETECTED"
				_tel_status.modulate = Color(1.0, 0.28, 0.22, 0.65 + 0.35 * sin(escape_timer_sec * 14.0))
			elif _shot_t >= 2.50:
				_tel_status.text = "BRAKE LOCK  //  EVASIVE MANEUVER"
				_tel_status.modulate = Color(1.0, 0.72, 0.22)
			else:
				_tel_status.text = "LINK ACTIVE  ·  SQUAD HAMMER-1  ·  4 CREW"
				_tel_status.modulate = Color(0.45, 0.84, 0.62)
		if _wave_ctrl != null:
			_wave_ctrl.update_wave(escape_timer_sec, 0.08 if impacted else (1.0 if _shot_t >= 2.50 else 0.52), impacted)

		# Switch live radio lines mid-shot!
		if _speaker_lbl != null and _sub_lbl != null:
			if _shot_t < 2.2:
				_speaker_lbl.text = "BRAVO-ACTUAL · 148.42 MHz · 21:38 PDT"
				_sub_lbl.text = "\"Confirm relay power, sweep the perimeter, report any biological contact. Weapons free.\""
			elif _shot_t < 3.6:
				_speaker_lbl.text = "SGT. MILLER · HAMMER-1 LEAD"
				_sub_lbl.text = "\"Copy, approaching Km 0—wait, there's something in the road—HOLD ON—\""
			else:
				_speaker_lbl.text = "VHF 148.42 MHz"
				_sub_lbl.text = "[ STATIC ]"
	else:
		if _telemetry_root != null: _telemetry_root.visible = false
		_restore_headlights()

		if _player != null and _player.camera_pivot != null:
			if _shot_idx == 1:
				# Eyelid blink wake-up inside the REAL stamped-steel OD-green cab turning onto dead Miller!
				_fade_rect.color.a = clampf(1.0 - (_shot_t / 1.4), 0.0, 1.0)
				var blink := sin(clampf(_shot_t / 2.2, 0.0, 1.0) * PI * 2.0) * 0.14 if _shot_t < 2.2 else 0.0
				var open_lid := clampf((_shot_t - 0.5) / 2.0, 0.0, 1.0)
				var lid_h := clampf(0.46 * (1.0 - open_lid) + maxf(0.0, blink), 0.0, 0.50)
				_lid_top.anchor_bottom = lid_h; _lid_bot.anchor_top = 1.0 - lid_h
				impact_aberration = 0.005 * maxf(0.0, 1.0 - _shot_t / 2.2)
				var cab_p := _get_van_marker_local_world("DriverEyeMarker", _crash_origin + Vector3(0.0, 1.45, 0.0))
				var miller_p := _van_node.to_global(Vector3(-1.42, 1.24, 0.44)) if _van_node != null else _crash_origin
				var windshield_p := _van_node.to_global(Vector3(-4.2, 1.24, 0.12)) if _van_node != null else _crash_origin + Vector3.FORWARD * 4.0
				_player.camera_pivot.global_position = cab_p
				_player.camera_pivot.look_at(windshield_p.lerp(miller_p, clampf(u * 1.4, 0.0, 1.0)), Vector3.UP)
				if _player.camera != null: _player.camera.fov = 52.0
			elif _shot_idx == 2:
				# Low sweeping exterior reveal of the wet HAMMER-1 wreck, flare, radiator steam & arc sparks!
				_fade_rect.color.a = 0.0
				_lid_top.anchor_bottom = 0.0; _lid_bot.anchor_top = 1.0
				if not _storm_swelled:
					_storm_swelled = true
					if _audio != null:
						_audio.force_sheltered = false
						_audio.play_world_sfx_3d("van_door_open", _crash_origin, 3.0)
				var p0 := _van_node.to_global(Vector3(-4.8, 1.08, 4.4)) if _van_node != null else _crash_origin + Vector3(4.0, 1.1, 4.0)
				var p1 := _van_node.to_global(Vector3(3.8, 1.42, 4.9)) if _van_node != null else _crash_origin + Vector3(-3.0, 1.4, 4.5)
				var lk := _van_node.to_global(Vector3(-0.3, 1.25, 0.0)) if _van_node != null else _crash_origin
				_player.camera_pivot.global_position = p0.lerp(p1, u)
				_player.camera_pivot.look_at(lk, Vector3.UP)
				if _player.camera != null: _player.camera.fov = 44.0
			elif _shot_idx == 3:
				# Clean wide dolly pulling back out the open rear barn doors revealing the whole dressed troop bay!
				_fade_rect.color.a = 0.0
				var p0 := _van_node.to_global(Vector3(2.9, 1.38, 0.0)) if _van_node != null else _crash_origin + Vector3(0.0, 1.4, 2.5)
				var p1 := _van_node.to_global(Vector3(5.6, 1.54, -0.32)) if _van_node != null else _crash_origin + Vector3(0.0, 1.5, 5.5)
				var lk := _van_node.to_global(Vector3(0.85, 0.92, 0.02)) if _van_node != null else _crash_origin
				_player.camera_pivot.global_position = p0.lerp(p1, u)
				_player.camera_pivot.look_at(lk, Vector3.UP)
				if _player.camera != null: _player.camera.fov = 50.0
			elif _shot_idx == 4:
				# Looking FORWARD down the REAL headlights: motionless Woodland Being far ahead -> blink -> gone!
				_fade_rect.color.a = 0.0
				var cam_p := _van_node.to_global(Vector3(-2.6, 1.52, -2.05)) if _van_node != null else _crash_origin + Vector3(0.0, 1.5, 2.0)
				var lk := _van_node.to_global(Vector3(-14.0, 1.42, 0.45)) if _van_node != null else _crash_origin + Vector3(0.0, 1.4, -14.0)
				_player.camera_pivot.global_position = cam_p
				_player.camera_pivot.look_at(lk, Vector3.UP)
				if _player.camera != null: _player.camera.fov = lerpf(50.0, 46.0, u)
				if _scare_entity != null and is_instance_valid(_scare_entity):
					if raw_u >= 0.58 and raw_u < 0.72:
						# Electrical stutter flicker -> entity vanishes on the dark beat!
						_set_headlights_mult(0.08 if fmod(_shot_t, 0.14) < 0.07 else 0.95)
						if not _scare_vanished and raw_u >= 0.65:
							_scare_vanished = true
							_scare_entity.visible = false
							if _audio != null: _audio.play_world_sfx_3d("radio_squelch", _crash_origin, -6.0)
					elif raw_u >= 0.72:
						_set_headlights_mult(1.0)
						_scare_entity.visible = false
					else:
						_scare_entity.visible = true
			elif _shot_idx == 5:
				# Final title payoff + smooth crane glide into live gameplay camera!
				_fade_rect.color.a = 0.0
				if _scare_entity != null and is_instance_valid(_scare_entity):
					_scare_entity.visible = false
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
		_screen_fx_mat.set_shader_parameter("rain_amount", 0.0)
		_screen_fx_mat.set_shader_parameter("aberration", impact_aberration)

	if _title_box != null:
		if _shot_idx == 5:
			_title_box.visible = true
			_title_box.modulate.a = minf(clampf(_shot_t / 0.9, 0.0, 1.0), clampf((dur - _shot_t) / 1.1, 0.0, 1.0))
		else:
			_title_box.visible = false

	if _subtitle_box != null:
		var s_in := clampf(_shot_t / 0.40, 0.0, 1.0)
		var s_out := clampf((dur - _shot_t) / 0.40, 0.0, 1.0)
		_subtitle_box.modulate.a = 1.0 if _shot_idx == 0 else minf(s_in, s_out)
		_subtitle_box.visible = UISettingsState.get_state().subtitles_enabled and _sub_lbl.text != ""

	if _shot_t >= dur:
		_shot_idx += 1
		if _shot_idx >= SHOT_DURS.size(): force_complete_immediately()
		else: _enter_shot(_shot_idx)


func _enter_shot(idx: int) -> void:
	_shot_idx = idx
	_shot_t = 0.0
	stage = idx
	var inp := InputRebindService.get_service()
	var lines := [
		["BRAVO-ACTUAL · 148.42 MHz · 21:38 PDT", "\"Confirm relay power, sweep the perimeter, report any biological contact. Weapons free.\""],
		["SQUAD HAMMER-1 · POST-IMPACT", ""],
		["", ""],
		["BRAVO-ACTUAL · 148.42 MHz", "\"Hammer-1, do you copy? If you walked out—grab your sidearm [2], torch [%s], and pack [%s].\"" % [inp.get_action_key_label("toggle_flashlight"), inp.get_action_key_label("toggle_inventory")]],
		["", ""],
		["BRAVO-ACTUAL · 148.42 MHz", "\"Power three valley relays to call extraction... You're the last one on net. Good luck.\""],
	]
	if _speaker_lbl != null: _speaker_lbl.text = lines[idx][0]
	if _sub_lbl != null: _sub_lbl.text = lines[idx][1]
	if _audio != null:
		_audio.force_sheltered = (idx == 0 or idx == 1)
		if idx in [0, 3, 5]: _audio.play_world_sfx_3d("radio_squelch", _crash_origin, -4.0)
		elif idx == 1: _audio.play_voice_tag("gasp", -2.0, 0.90)


func _locate_live_van_nodes() -> void:
	var tree_root := get_tree().get_root()
	if tree_root != null:
		_van_node = tree_root.find_child("WreckedCargoVan", true, false) as Node3D
		if _van_node != null:
			_van_headlights.clear()
			_van_headlight_base.clear()
			for n in _van_node.find_children("*", "SpotLight3D", true, false):
				var sp := n as SpotLight3D
				_van_headlights.append(sp)
				_van_headlight_base.append(sp.light_energy)


func _get_van_marker_local_world(mname: String, fallback: Vector3) -> Vector3:
	if _van_node != null and is_instance_valid(_van_node):
		var mk := _van_node.get_node_or_null(mname) as Node3D
		if mk != null: return mk.global_position
	return fallback


func _get_van_exit_pos() -> Vector3:
	return _get_van_marker_local_world("ExitShoulderMarker", _exit_world_pos)


class _RadioWaveControl:
	extends Control
	var _t: float = 0.0
	var _amp: float = 0.5
	var _lost: bool = false
	func update_wave(t: float, amp: float, lost: bool) -> void:
		_t = t; _amp = amp; _lost = lost
		queue_redraw()
	func _draw() -> void:
		var w := size.x; var h := size.y; var cy := h * 0.5
		var col := Color(1.0, 0.24, 0.18, 0.85) if _lost else Color(0.42, 0.90, 0.62, 0.90)
		draw_line(Vector2(0.0, cy), Vector2(w, cy), Color(col.r, col.g, col.b, 0.18), 1.0)
		var pts := PackedVector2Array()
		var steps := 96
		for i in range(steps + 1):
			var u := float(i) / float(steps)
			var env := sin(u * PI)
			var n := sin(u * 38.0 + _t * 22.0) * 0.45 + sin(u * 71.0 - _t * 31.0) * 0.35 + sin(u * 13.0 + _t * 9.0) * 0.20
			var y := cy + n * (h * 0.42) * _amp * env
			pts.append(Vector2(u * w, y))
		draw_polyline(pts, col, 2.2, true)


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

	# Minimalist tactical VHF telemetry overlay for Shot 0 black audio cold open
	_telemetry_root = CenterContainer.new()
	_telemetry_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_telemetry_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_telemetry_root)

	var tvb := VBoxContainer.new()
	tvb.alignment = BoxContainer.ALIGNMENT_CENTER
	tvb.add_theme_constant_override("separation", 14)
	_telemetry_root.add_child(tvb)

	_tel_header = Label.new()
	_tel_header.text = "OCT 24, 1998  ·  21:38 PDT  ·  CASCADE SECTOR 04"
	_tel_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(_tel_header, DetourUITheme.FONT_TECH, 13, Color(0.72, 0.78, 0.76, 0.85))
	tvb.add_child(_tel_header)

	_wave_ctrl = _RadioWaveControl.new()
	_wave_ctrl.custom_minimum_size = Vector2(560, 72)
	_wave_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tvb.add_child(_wave_ctrl)

	_tel_speed = Label.new()
	_tel_speed.text = "SPD  58 MPH   ·   HDG  314° NW"
	_tel_speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(_tel_speed, DetourUITheme.FONT_MONO, 15, Color(0.54, 0.88, 0.68))
	tvb.add_child(_tel_speed)

	_tel_status = Label.new()
	_tel_status.text = "LINK ACTIVE  ·  SQUAD HAMMER-1  ·  4 CREW"
	_tel_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(_tel_status, DetourUITheme.FONT_TECH, 12, Color(0.45, 0.84, 0.62))
	tvb.add_child(_tel_status)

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
