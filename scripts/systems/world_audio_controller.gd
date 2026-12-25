class_name WorldAudioController
extends Node

# Coordinator and public interface for spatial audio, locomotion foley,
# physiological audio, environmental ambience, weather loops, wildlife SFX,
# occlusion, and UI feedback. Subsystems live under scripts/systems/audio/.

var dread_level: float = 0.0
var force_sheltered: bool = false

var _player: ThirdPersonPlayer
var _sampler: TerrainSampler
var _origin: FloatingOrigin
var _clock: WorldClockWeather
var _inventory: SurvivalInventory
var _delta_store: ChunkDeltaStore

var _footstep_banks: Dictionary = {}
var _sfx_banks: Dictionary = {}
var _voice_banks: Dictionary = {}
var _heartbeat_clip: AudioStream = null

var _pool := AudioPool.new()
var _captions := AudioCaptionManager.new()
var _occlusion := AudioOcclusion.new()
var _spatial_mgr := SpatialAudioManager.new()
var _footsteps := PlayerFootsteps.new()
var _gear_audio := PlayerGearAudio.new()
var _phys_audio := PlayerPhysiologicalAudio.new()
var _ambience := EnvironmentalAmbience.new()
var _wildlife := WildlifeAudio.new()
var _generators := GeneratorAudio.new()
var _ui_feedback := UIAudioFeedback.new()
var _reactive := ReactiveSoundscapes.new()
var _threats_ref: ThreatsSystem = null


func bind_threats_system(p_threats: ThreatsSystem, p_blueprint: WorldBlueprint = null) -> void:
	_threats_ref = p_threats
	_reactive.set_blueprint(p_blueprint)


func setup(
	p_player: ThirdPersonPlayer,
	p_sampler: TerrainSampler,
	p_origin: FloatingOrigin,
	p_clock: WorldClockWeather,
	p_inventory: SurvivalInventory = null,
	p_delta_store: ChunkDeltaStore = null
) -> void:
	_player = p_player
	_sampler = p_sampler
	_origin = p_origin
	_clock = p_clock
	_inventory = p_inventory
	_delta_store = p_delta_store

	if _player != null:
		_footsteps.reset_for_player(_player)
		if _player.has_signal("jumped"):
			_player.jumped.connect(_on_player_jumped)
		if _player.has_signal("landed"):
			_player.landed.connect(_on_player_landed)
		if _player.has_signal("crouch_changed"):
			_player.crouch_changed.connect(_on_player_crouch_changed)

	_pool.cache_bus_effects()
	var banks: Dictionary = AudioBankLoader.scan_audio_libraries()
	_footstep_banks = banks["footstep_banks"]
	_sfx_banks = banks["sfx_banks"]
	_voice_banks = banks["voice_banks"]
	_heartbeat_clip = banks["heartbeat_clip"]

	_pool.build_players(self)
	_reactive.setup(self)
	AudioListenerSync.sync_listener_transform(_pool.listener, _player)
	if _pool.listener != null:
		_pool.listener.make_current()

	if not DisplayServer.get_name().contains("headless"):
		print("[WorldAudio] Loaded %d footstep surfaces, %d sfx, %d voice banks, %d loops, heartbeat=%s" % [
			_footstep_banks.size(),
			_sfx_banks.size(),
			_voice_banks.size(),
			_pool.loop_players.size(),
			str(_heartbeat_clip != null),
		])


static func configure_spatial_player(
	p3: AudioStreamPlayer3D,
	unit_size_m: float,
	max_dist_m: float,
	cutoff_hz: float = 6500.0,
	filter_db: float = -18.0,
	panning: float = 1.15,
	use_doppler: bool = false
) -> void:
	SpatialAudioManager.configure_spatial_player(p3, unit_size_m, max_dist_m, cutoff_hz, filter_db, panning, use_doppler)


func _physics_process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return

	AudioListenerSync.sync_listener_transform(_pool.listener, _player)
	_ambience.step_shelter_and_critical_muffle(delta, force_sheltered, _player, _inventory, dread_level, _pool)
	_occlusion.step_spatial_occlusion(delta, _player, _pool, _generators.gen_hum_players)
	_footsteps.step_footsteps_and_gear(
		_player, _sampler, _origin, _clock, _footstep_banks, _sfx_banks,
		_pool.foot_players, _gear_audio, _pool.gear_players, _captions
	)
	_phys_audio.step_breathing_and_heartbeat(
		delta, _player, _inventory, dread_level, _footsteps.get_current_surface(),
		_voice_banks, _heartbeat_clip, _pool
	)
	WeatherAudio.step_weather_loops(delta, _clock, _ambience.get_indoor_factor(), _pool.loop_players)
	_ambience.step_river_spatial(delta, _player, _sampler, _origin, _pool)
	_reactive.step(delta, _player, _sampler, _origin, _clock, _delta_store, _ambience.get_indoor_factor(), _threats_ref)
	var duck_db := _reactive.get_silence_duck_db()
	if duck_db < -0.5 and _pool.amb_lpf != null:
		var duck_t := clampf(-duck_db / 11.0, 0.0, 1.0)
		_pool.amb_lpf.cutoff_hz = minf(_pool.amb_lpf.cutoff_hz, lerpf(20500.0, 420.0, duck_t))
	_wildlife.step_healthy_canopy_wildlife_sfx(
		delta, _player, _sampler, _origin, _clock, _sfx_banks, _spatial_mgr, _pool, _captions, duck_db < -3.0
	)


func _exit_tree() -> void:
	_pool.clear_listener()


func get_listener_local_pos() -> Vector3:
	return AudioListenerSync.get_listener_local_pos(_pool.listener, _player)


func sample_occlusion_to(source_local_pos: Vector3) -> float:
	return AudioOcclusion.sample_occlusion_to(_player, _pool.listener, source_local_pos)


func sync_generator_hum(site_id: int, anchor_node: Node3D) -> void:
	_generators.sync_generator_hum(site_id, anchor_node, _sfx_banks)


func play_voice_tag(bank_key: String, vol_db: float = -4.0, pitch: float = 1.0) -> void:
	_phys_audio.play_voice_clip(_pool.voice_player, _voice_banks, bank_key, vol_db, pitch)


func play_gear_sfx(tag: String, volume_db: float = 0.0, pitch_override: float = -1.0) -> void:
	_gear_audio.play_gear_sfx(AudioEvent.create_gear(tag, volume_db, pitch_override), _sfx_banks, _pool.gear_players, _captions)


func play_world_sfx_3d(tag: String, local_pos: Vector3, volume_db: float = 2.0, caption_enabled: bool = true) -> void:
	_spatial_mgr.play_world_sfx_3d(AudioEvent.create_spatial(tag, local_pos, volume_db, caption_enabled), _sfx_banks, _pool, _player, _captions)


func play_ui_sfx(tag: String, volume_db: float = -2.0) -> void:
	_ui_feedback.play_ui_sfx(AudioEvent.create_ui(tag, volume_db), _sfx_banks, _pool.ui_player)


func get_current_surface() -> String:
	return _footsteps.get_current_surface()


func is_sheltered() -> bool:
	return _ambience.is_sheltered()


func on_player_landed_heavy(impact_speed: float) -> void:
	if _player != null and not _player.has_signal("landed"):
		_on_player_landed(impact_speed, impact_speed * 0.35)


func _on_player_jumped(from_crouch: bool) -> void:
	_footsteps.on_player_jumped(
		from_crouch, _player, _sampler, _origin, _clock,
		_footstep_banks, _sfx_banks, _voice_banks, _pool, _gear_audio, _phys_audio, _captions
	)


func _on_player_landed(impact_speed: float, fall_height_m: float) -> void:
	_footsteps.on_player_landed(
		self, impact_speed, fall_height_m, _player, _sampler, _origin, _clock,
		_footstep_banks, _sfx_banks, _voice_banks, _pool, _phys_audio
	)


func _on_player_crouch_changed(crouching: bool) -> void:
	_footsteps.on_player_crouch_changed(crouching, _sfx_banks, _gear_audio, _pool.gear_players, _captions)
