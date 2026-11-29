class_name WorldAudioController
extends Node

## Phase 1 Core Spatial Audio & World SFX Controller.
## Loads sourced external CC0 audio clips from res://assets/audio/... gracefully
## (stays silent without errors until audio files are dropped into the folders).

const AUDIO_ROOT: String = "res://assets/audio/"
const FOOTSTEP_DIR: String = AUDIO_ROOT + "footsteps/"
const WEATHER_DIR: String = AUDIO_ROOT + "weather/"
const AMBIENCE_DIR: String = AUDIO_ROOT + "ambience/"
const SFX_DIR: String = AUDIO_ROOT + "sfx/"

const WALK_STRIDE_M: float = 1.45
const SPRINT_STRIDE_M: float = 2.05
const SFX_POOL_SIZE: int = 8

var _player: ThirdPersonPlayer
var _sampler: TerrainSampler
var _origin: FloatingOrigin
var _clock: WorldClockWeather

var _footstep_banks: Dictionary = {} # surface_tag -> Array[AudioStream]
var _sfx_banks: Dictionary = {}      # tag -> Array[AudioStream]
var _loop_players: Dictionary = {}   # loop_key -> AudioStreamPlayer
var _footstep_player: AudioStreamPlayer
var _gear_player: AudioStreamPlayer
var _river_player: AudioStreamPlayer3D
var _ui_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer3D] = []
var _sfx_pool_idx: int = 0

var _last_local_pos: Vector3 = Vector3.ZERO
var _stride_accum: float = 0.0
var _last_flashlight_on: bool = true
var _indoor_factor: float = 0.0
var _indoor_target: float = 0.0
var _ray_timer: float = 0.0
var _current_surface: String = "forest"

# Cached DSP effects (from default_bus_layout.tres)
var _amb_lpf: AudioEffectLowPassFilter = null
var _wx_lpf: AudioEffectLowPassFilter = null
var _foot_rev: AudioEffectReverb = null
var _sfx_rev: AudioEffectReverb = null


func setup(p_player: ThirdPersonPlayer, p_sampler: TerrainSampler, p_origin: FloatingOrigin, p_clock: WorldClockWeather) -> void:
	_player = p_player
	_sampler = p_sampler
	_origin = p_origin
	_clock = p_clock

	if _player != null:
		_last_local_pos = _player.global_position
		_last_flashlight_on = _player.flashlight_enabled

	_cache_bus_effects()
	_scan_audio_libraries()
	_build_players()

	if not DisplayServer.get_name().contains("headless"):
		print("[WorldAudio] Loaded %d footstep banks, %d sfx banks, %d ambient loops" % [
			_footstep_banks.size(),
			_sfx_banks.size(),
			_loop_players.size(),
		])


func _cache_bus_effects() -> void:
	var amb_idx: int = AudioServer.get_bus_index("Ambience")
	if amb_idx >= 0 and AudioServer.get_bus_effect_count(amb_idx) > 0:
		_amb_lpf = AudioServer.get_bus_effect(amb_idx, 0) as AudioEffectLowPassFilter

	var wx_idx: int = AudioServer.get_bus_index("Weather")
	if wx_idx >= 0 and AudioServer.get_bus_effect_count(wx_idx) > 0:
		_wx_lpf = AudioServer.get_bus_effect(wx_idx, 0) as AudioEffectLowPassFilter

	var foot_idx: int = AudioServer.get_bus_index("Footsteps")
	if foot_idx >= 0 and AudioServer.get_bus_effect_count(foot_idx) > 0:
		_foot_rev = AudioServer.get_bus_effect(foot_idx, 0) as AudioEffectReverb

	var sfx_idx: int = AudioServer.get_bus_index("WorldSFX")
	if sfx_idx >= 0 and AudioServer.get_bus_effect_count(sfx_idx) > 0:
		_sfx_rev = AudioServer.get_bus_effect(sfx_idx, 0) as AudioEffectReverb


func _scan_audio_libraries() -> void:
	for surf in ["forest", "mud", "gravel", "asphalt", "rock", "snow", "ash", "water", "wood", "metal"]:
		var clips := _load_dir_streams(FOOTSTEP_DIR + String(surf))
		if not clips.is_empty():
			_footstep_banks[String(surf)] = clips

	for tag in ["flashlight_click", "pickup", "breaker_throw", "generator_start", "door_creak", "land_heavy", "compass_click", "paper_turn"]:
		var t_str: String = String(tag)
		var clips := _load_dir_streams(SFX_DIR + t_str)
		if clips.is_empty():
			var single := _try_load_audio(SFX_DIR + t_str)
			if single != null:
				clips.append(single)
		if not clips.is_empty():
			_sfx_banks[t_str] = clips


func _build_players() -> void:
	# Player-owned footsteps & gear use 2D players so third-person camera boom distance doesn't mute them
	_footstep_player = AudioStreamPlayer.new()
	_footstep_player.name = "FootstepPlayer"
	_footstep_player.bus = _safe_bus("Footsteps")
	add_child(_footstep_player)

	_gear_player = AudioStreamPlayer.new()
	_gear_player.name = "GearSfxPlayer"
	_gear_player.bus = _safe_bus("WorldSFX")
	add_child(_gear_player)

	_ui_player = AudioStreamPlayer.new()
	_ui_player.name = "UISfxPlayer"
	_ui_player.bus = _safe_bus("UI")
	add_child(_ui_player)

	for i in SFX_POOL_SIZE:
		var p3 := AudioStreamPlayer3D.new()
		p3.name = "WorldSFX3D_%d" % i
		p3.bus = _safe_bus("WorldSFX")
		p3.unit_size = 10.0
		p3.max_distance = 55.0
		add_child(p3)
		_sfx_pool.append(p3)

	var loop_defs := {
		"rain_light": [WEATHER_DIR + "rain_light", "Weather"],
		"rain_heavy": [WEATHER_DIR + "rain_heavy", "Weather"],
		"blizzard_wind": [WEATHER_DIR + "blizzard_wind", "Weather"],
		"forest_wind": [AMBIENCE_DIR + "forest_wind", "Ambience"],
		"night_forest": [AMBIENCE_DIR + "night_forest", "Ambience"],
	}
	for k in loop_defs:
		var stream := _try_load_audio(String(loop_defs[k][0]))
		if stream != null:
			var ap := AudioStreamPlayer.new()
			ap.name = "Loop_" + String(k)
			ap.bus = _safe_bus(String(loop_defs[k][1]))
			ap.stream = stream
			ap.volume_db = -60.0
			add_child(ap)
			ap.play()
			_loop_players[String(k)] = ap

	var river_stream := _try_load_audio(AMBIENCE_DIR + "river_rush")
	if river_stream != null:
		_river_player = AudioStreamPlayer3D.new()
		_river_player.name = "RiverSpatial3D"
		_river_player.bus = _safe_bus("Ambience")
		_river_player.stream = river_stream
		_river_player.unit_size = 14.0
		_river_player.max_distance = 75.0
		_river_player.volume_db = -60.0
		add_child(_river_player)
		_river_player.play()


func _physics_process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return

	_step_shelter_occlusion(delta)
	_step_footsteps_and_gear()
	_step_weather_and_ambience(delta)


func _step_shelter_occlusion(delta: float) -> void:
	_ray_timer -= delta
	if _ray_timer <= 0.0:
		_ray_timer = 0.25
		var space := _player.get_world_3d().direct_space_state
		if space != null:
			var from_p: Vector3 = _player.global_position + Vector3(0.0, 1.5, 0.0)
			var to_p: Vector3 = from_p + Vector3(0.0, 8.0, 0.0)
			var q := PhysicsRayQueryParameters3D.create(from_p, to_p)
			q.exclude = [_player.get_rid()]
			var hit := space.intersect_ray(q)
			_indoor_target = 1.0 if not hit.is_empty() else 0.0

	_indoor_factor = lerpf(_indoor_factor, _indoor_target, clampf(delta * 4.5, 0.02, 1.0))

	if _amb_lpf != null:
		_amb_lpf.cutoff_hz = lerpf(20500.0, 1400.0, _indoor_factor)
	if _wx_lpf != null:
		_wx_lpf.cutoff_hz = lerpf(20500.0, 920.0, _indoor_factor)
	if _foot_rev != null:
		_foot_rev.wet = lerpf(0.0, 0.22, _indoor_factor)
	if _sfx_rev != null:
		_sfx_rev.wet = lerpf(0.0, 0.24, _indoor_factor)


func _step_footsteps_and_gear() -> void:
	# Flashlight click detection
	if _player.flashlight_enabled != _last_flashlight_on:
		_last_flashlight_on = _player.flashlight_enabled
		play_gear_sfx("flashlight_click", -2.0)

	var cur_pos: Vector3 = _player.global_position
	var horiz_d: float = Vector2(cur_pos.x - _last_local_pos.x, cur_pos.z - _last_local_pos.z).length()
	_last_local_pos = cur_pos

	# Ignore teleports or floating-origin shifts
	if horiz_d > 5.0:
		return

	if _player.is_on_floor() and horiz_d > 0.002:
		_stride_accum += horiz_d
		var stride_len: float = SPRINT_STRIDE_M if _player.is_sprinting_now else WALK_STRIDE_M
		if _stride_accum >= stride_len:
			_stride_accum = 0.0
			_current_surface = _detect_surface_tag()
			_play_footstep(_current_surface, _player.is_sprinting_now)
	else:
		_stride_accum = minf(_stride_accum, 0.35)


func _detect_surface_tag() -> String:
	if _clock != null and _clock.snow_cover >= 0.42:
		return "snow"
	if _sampler == null or _origin == null:
		return "forest"

	var wp: Vector3 = _origin.local_to_world(_player.global_position)
	var road_info: Dictionary = _sampler.get_road_info(wp.x, wp.z)
	if bool(road_info.get("on_road", false)):
		return "asphalt" if int(road_info.get("road_kind", 0)) == 0 else "gravel"

	var riv_info: Dictionary = _sampler.get_river_info(wp.x, wp.z)
	if float(riv_info.get("dist", 9999.0)) < float(riv_info.get("width", 0.0)) * 0.65:
		return "water"

	var sp: Dictionary = _sampler.sample_point(wp.x, wp.z)
	var bid: int = int(sp.get("biome", 0))
	return String(BiomeRegistry.get_spec(bid).get("surface_tag", "forest"))


func _play_footstep(surface_tag: String, is_sprinting: bool) -> void:
	var bank: Array = _footstep_banks.get(surface_tag, _footstep_banks.get("forest", []))
	if bank.is_empty() or _footstep_player == null:
		return
	var clip: AudioStream = bank[randi() % bank.size()] as AudioStream
	if clip == null:
		return
	_footstep_player.stream = clip
	_footstep_player.pitch_scale = randf_range(0.92, 1.10) * (1.06 if is_sprinting else 1.0)
	_footstep_player.volume_db = (2.5 if is_sprinting else -1.0) + randf_range(-1.0, 1.0)
	_footstep_player.play()


func on_player_landed_heavy(impact_speed: float) -> void:
	if _player == null:
		return
	var vol: float = clampf(lerpf(-3.0, 3.0, (impact_speed - 5.0) / 10.0), -3.0, 3.0)
	if _sfx_banks.has("land_heavy"):
		play_gear_sfx("land_heavy", vol)
	else:
		_play_footstep(_detect_surface_tag(), true)


func _step_weather_and_ambience(delta: float) -> void:
	if _clock == null:
		return
	var w: int = _clock.weather
	var dark: float = _clock.get_darkness_factor()
	var shelter_att: float = -7.0 * _indoor_factor

	var targets := {
		"rain_light": -60.0,
		"rain_heavy": -60.0,
		"blizzard_wind": -60.0,
		"forest_wind": -12.0,
		"night_forest": lerpf(-60.0, -11.0, smoothstep(0.45, 0.85, dark)),
	}

	match w:
		WorldClockWeather.WeatherState.DRIZZLE:
			targets["rain_light"] = -9.0 + shelter_att
			targets["forest_wind"] = -14.0
		WorldClockWeather.WeatherState.HEAVY_RAIN:
			targets["rain_heavy"] = -6.0 + shelter_att
			targets["forest_wind"] = -10.0
		WorldClockWeather.WeatherState.SLEET:
			targets["rain_heavy"] = -8.0 + shelter_att
			targets["blizzard_wind"] = -12.0 + shelter_att
		WorldClockWeather.WeatherState.WINTER_BLIZZARD:
			targets["blizzard_wind"] = -5.0 + shelter_att
			targets["forest_wind"] = -16.0
		WorldClockWeather.WeatherState.DENSE_FOG:
			targets["forest_wind"] = -16.0
		WorldClockWeather.WeatherState.CLEAR_SKIES, WorldClockWeather.WeatherState.PARTLY_CLOUDY:
			targets["forest_wind"] = -13.0

	var fade_t: float = clampf(delta * 1.8, 0.01, 1.0)
	for k in _loop_players:
		var ap: AudioStreamPlayer = _loop_players[k] as AudioStreamPlayer
		if is_instance_valid(ap):
			ap.volume_db = lerpf(ap.volume_db, float(targets.get(k, -60.0)), fade_t)

	if _river_player != null and is_instance_valid(_river_player) and _sampler != null and _origin != null:
		var wp: Vector3 = _origin.local_to_world(_player.global_position)
		var rinfo: Dictionary = _sampler.get_river_info(wp.x, wp.z)
		var rdist: float = float(rinfo.get("dist", 9999.0))
		if rdist < 65.0:
			var r_vol: float = lerpf(-2.0, -32.0, clampf(rdist / 65.0, 0.0, 1.0)) + shelter_att * 0.5
			_river_player.global_position = _player.global_position + Vector3(0.0, -0.5, 0.0)
			_river_player.volume_db = lerpf(_river_player.volume_db, r_vol, fade_t)
		else:
			_river_player.volume_db = lerpf(_river_player.volume_db, -60.0, fade_t)


func play_gear_sfx(tag: String, volume_db: float = 0.0) -> void:
	var bank: Array = _sfx_banks.get(tag, [])
	if bank.is_empty() or _gear_player == null:
		return
	_gear_player.stream = bank[randi() % bank.size()] as AudioStream
	_gear_player.pitch_scale = randf_range(0.95, 1.05)
	_gear_player.volume_db = volume_db
	_gear_player.play()


func play_world_sfx_3d(tag: String, local_pos: Vector3, volume_db: float = 2.0) -> void:
	var bank: Array = _sfx_banks.get(tag, [])
	if bank.is_empty() or _sfx_pool.is_empty():
		return
	var p3: AudioStreamPlayer3D = _sfx_pool[_sfx_pool_idx % _sfx_pool.size()]
	_sfx_pool_idx += 1
	p3.global_position = local_pos
	p3.stream = bank[randi() % bank.size()] as AudioStream
	p3.pitch_scale = randf_range(0.95, 1.05)
	p3.volume_db = volume_db
	p3.play()


func play_ui_sfx(tag: String, volume_db: float = -2.0) -> void:
	var bank: Array = _sfx_banks.get(tag, [])
	if bank.is_empty() or _ui_player == null:
		return
	_ui_player.stream = bank[randi() % bank.size()] as AudioStream
	_ui_player.pitch_scale = randf_range(0.97, 1.03)
	_ui_player.volume_db = volume_db
	_ui_player.play()


func get_current_surface() -> String:
	return _current_surface


func is_sheltered() -> bool:
	return _indoor_factor > 0.5


func _safe_bus(bus_name: String) -> StringName:
	return StringName(bus_name) if AudioServer.get_bus_index(bus_name) >= 0 else &"Master"


func _try_load_audio(base_path_no_ext: String) -> AudioStream:
	for ext in [".ogg", ".wav", ".mp3"]:
		var full: String = base_path_no_ext + String(ext)
		if ResourceLoader.exists(full):
			return ResourceLoader.load(full) as AudioStream
	return null


func _load_dir_streams(dir_path: String) -> Array:
	var out: Array = []
	var da := DirAccess.open(dir_path)
	if da == null:
		return out
	da.list_dir_begin()
	var fname: String = da.get_next()
	while fname != "":
		if not da.current_is_dir():
			var low := fname.to_lower()
			if low.ends_with(".ogg") or low.ends_with(".wav") or low.ends_with(".mp3"):
				var s := ResourceLoader.load(dir_path + "/" + fname) as AudioStream
				if s != null:
					out.append(s)
		fname = da.get_next()
	da.list_dir_end()
	return out