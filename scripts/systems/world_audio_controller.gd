class_name WorldAudioController
extends Node

## Rich Spatial Audio, Locomotion Foley & Physiological Audio Controller.
## Drives:
## - Separate Walk / Run / Jump / Land surface-aware footsteps (3D collider + terrain)
## - Dynamic male protagonist breathing (exertion/stamina, hypothermia shivering, gasps)
## - Vocal jump efforts, heavy-landing pain grunts, and ash/rot biome coughs
## - Dynamic BPM-scaled heartbeat on low health, hypothermia, or rising dread/insanity
## - Bulletproof continuous Weather & Biome ambient loops, spatial river rushing,
##   and indoor/van-cab shelter LPF + reverb occlusion

const AUDIO_ROOT: String = "res://assets/audio/"
const FOOTSTEP_DIR: String = AUDIO_ROOT + "footsteps/"
const WEATHER_DIR: String = AUDIO_ROOT + "weather/"
const AMBIENCE_DIR: String = AUDIO_ROOT + "ambience/"
const SFX_DIR: String = AUDIO_ROOT + "sfx/"
const UI_DIR: String = AUDIO_ROOT + "ui/"
const VOICE_DIR: String = AUDIO_ROOT + "voice/"
const BODY_DIR: String = AUDIO_ROOT + "body/"

const CROUCH_STRIDE_M: float = 1.05
const WALK_STRIDE_M: float = 1.48
const SPRINT_STRIDE_M: float = 1.95
const SFX_POOL_SIZE: int = 8

const SFX_CAPTIONS: Dictionary = {
	"generator_start": "Diesel generator catches and settles into a steady idle",
	"breaker_throw": "Heavy power breaker snaps home",
	"door_creak": "Timber door hinges groan",
	"flashlight_click": "Halogen torch switch clicks",
	"compass_click": "Compass brass housing clicks shut",
	"radio_squelch": "VHF carrier static bursts",
	"van_door_kick": "Cargo van door latch breaks open",
	"stag_call": "Bull elk grunts in distant timber",
	"wolf_howl": "Distant wolf howls across the ridge",
	"wildlife_birds": "Forest birds scatter in healthy canopy",
	"wildlife_breeze": "Woodland birds call softly in breeze",
}

var _caption_cooldowns: Dictionary = {}
var _last_ui_hover_ms: int = -1000
var _bird_timer: float = 12.0

## External tension/insanity hook (0.0 calm .. 1.0 panic) for late-game encounters & relays
var dread_level: float = 0.0
## Forced indoor/cab shelter state (e.g., while trapped inside the wrecked van during Cold Open)
var force_sheltered: bool = false

var _player: ThirdPersonPlayer
var _sampler: TerrainSampler
var _origin: FloatingOrigin
var _clock: WorldClockWeather
var _inventory: SurvivalInventory
var _delta_store: ChunkDeltaStore

var _footstep_banks: Dictionary = {} # surface_tag -> { "flat": [], "walk": [], "run": [], "jump": [] }
var _last_clip_idx: Dictionary = {}
var _sfx_banks: Dictionary = {}
var _voice_banks: Dictionary = {}
var _loop_players: Dictionary = {}

var _foot_players: Array[AudioStreamPlayer] = []
var _foot_idx: int = 0
var _gear_players: Array[AudioStreamPlayer] = []
var _gear_idx: int = 0
var _land_player: AudioStreamPlayer
var _voice_player: AudioStreamPlayer
var _breath_player: AudioStreamPlayer
var _heart_player: AudioStreamPlayer
var _ui_player: AudioStreamPlayer
var _river_player: AudioStreamPlayer3D
var _listener: AudioListener3D = null
var _sfx_pool: Array[AudioStreamPlayer3D] = []
var _sfx_pool_meta: Array[Dictionary] = []
var _sfx_pool_idx: int = 0
var _gen_hum_players: Dictionary = {} # site_id -> {"player": AudioStreamPlayer3D, "occ": float}
var _occ_timer: float = 0.0
var _river_occ: float = 0.0
var _river_pos_world: Vector3 = Vector3.ZERO
var _river_pos_valid: bool = false
var _heartbeat_clip: AudioStream = null

var _last_local_pos: Vector3 = Vector3.ZERO
var _stride_accum: float = 0.0
var _last_flashlight_on: bool = true
var _indoor_factor: float = 0.0
var _indoor_target: float = 0.0
var _ray_timer: float = 0.0
var _current_surface: String = "forest"

var _exertion: float = 0.0
var _breath_timer: float = 1.6
var _heart_timer: float = 0.8
var _cough_timer: float = 18.0

var _amb_lpf: AudioEffectLowPassFilter = null
var _wx_lpf: AudioEffectLowPassFilter = null
var _foot_rev: AudioEffectReverb = null
var _sfx_rev: AudioEffectReverb = null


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
		_last_local_pos = _player.global_position
		_last_flashlight_on = _player.flashlight_enabled
		if _player.has_signal("jumped"):
			_player.jumped.connect(_on_player_jumped)
		if _player.has_signal("landed"):
			_player.landed.connect(_on_player_landed)
		if _player.has_signal("crouch_changed"):
			_player.crouch_changed.connect(_on_player_crouch_changed)

	_cache_bus_effects()
	_scan_audio_libraries()
	_build_players()

	if not DisplayServer.get_name().contains("headless"):
		print("[WorldAudio] Loaded %d footstep surfaces, %d sfx, %d voice banks, %d loops, heartbeat=%s" % [
			_footstep_banks.size(),
			_sfx_banks.size(),
			_voice_banks.size(),
			_loop_players.size(),
			str(_heartbeat_clip != null),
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
		var s_str: String = String(surf)
		var base_dir: String = FOOTSTEP_DIR + s_str
		var flat: Array = _load_dir_streams(base_dir)
		var walk_c: Array = _load_dir_streams(base_dir + "/walk")
		var run_c: Array = _load_dir_streams(base_dir + "/run")
		var jump_c: Array = _load_dir_streams(base_dir + "/jump")
		if not flat.is_empty() or not walk_c.is_empty() or not run_c.is_empty() or not jump_c.is_empty():
			_footstep_banks[s_str] = {
				"flat": flat,
				"walk": walk_c,
				"run": run_c,
				"jump": jump_c,
			}

	for tag in [
		"flashlight_click", "pickup", "breaker_throw", "generator_start",
		"door_creak", "land_heavy", "compass_click", "paper_turn",
		"van_seatbelt", "van_body_move", "van_door_open", "van_door_kick",
		"van_warning", "radio_squelch"
	]:
		var t_str: String = String(tag)
		var clips: Array = _load_dir_streams(SFX_DIR + t_str)
		if clips.is_empty():
			var single := _try_load_audio(SFX_DIR + t_str)
			if single != null:
				clips.append(single)
		if not clips.is_empty():
			_sfx_banks[t_str] = clips

	for uitag in ["ui_hover", "ui_click", "ui_confirm", "ui_error", "ui_tab", "ui_open", "ui_close", "ui_drop"]:
		var u_str: String = String(uitag)
		var uclips: Array = _load_dir_streams(UI_DIR + u_str)
		if uclips.is_empty():
			var usingle := _try_load_audio(UI_DIR + u_str)
			if usingle != null:
				uclips.append(usingle)
		if not uclips.is_empty():
			_sfx_banks[u_str] = uclips

	for wmap in [
		["wildlife_birds", AUDIO_ROOT + "wildlife/birds_forest.ogg"],
		["wildlife_breeze", AUDIO_ROOT + "wildlife/woodland_breeze_birds.ogg"],
		["wolf_howl", AUDIO_ROOT + "wildlife/wolf_howl_distant.ogg"],
		["stag_call", AUDIO_ROOT + "wildlife/stag_grunt.ogg"],
	]:
		var wtag: String = String(wmap[0])
		var wp: String = String(wmap[1])
		if ResourceLoader.exists(wp):
			var ws := ResourceLoader.load(wp) as AudioStream
			if ws != null:
				_sfx_banks[wtag] = [ws]

	for vtag in ["breath_normal", "breath_exertion", "breath_cold", "jump_effort", "land_pain", "cough", "gasp"]:
		var v_str: String = String(vtag)
		var vclips: Array = _load_dir_streams(VOICE_DIR + v_str)
		if vclips.is_empty():
			var vsingle := _try_load_audio(VOICE_DIR + v_str)
			if vsingle != null:
				vclips.append(vsingle)
		if not vclips.is_empty():
			_voice_banks[v_str] = vclips

	_heartbeat_clip = _try_load_audio(BODY_DIR + "heartbeat")
	if _heartbeat_clip == null:
		var hb_clips: Array = _load_dir_streams(BODY_DIR)
		if not hb_clips.is_empty():
			_heartbeat_clip = hb_clips[0] as AudioStream


static func configure_spatial_player(
	p3: AudioStreamPlayer3D,
	unit_size_m: float,
	max_dist_m: float,
	cutoff_hz: float = 6500.0,
	filter_db: float = -18.0,
	panning: float = 1.15,
	use_doppler: bool = false
) -> void:
	if p3 == null:
		return
	p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p3.unit_size = unit_size_m
	p3.max_distance = max_dist_m
	p3.attenuation_filter_cutoff_hz = cutoff_hz
	p3.attenuation_filter_db = filter_db
	p3.panning_strength = panning
	p3.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP if use_doppler else AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED


func _build_players() -> void:
	_listener = AudioListener3D.new()
	_listener.name = "PlayerEarsListener"
	add_child(_listener)
	_sync_listener_transform()
	_listener.make_current()

	for i in 3:
		var fp := AudioStreamPlayer.new()
		fp.name = "FootstepPlayer_%d" % i
		fp.bus = _safe_bus("Footsteps")
		add_child(fp)
		_foot_players.append(fp)

	for i in 4:
		var gp := AudioStreamPlayer.new()
		gp.name = "GearSfxPlayer_%d" % i
		gp.bus = _safe_bus("WorldSFX")
		add_child(gp)
		_gear_players.append(gp)

	_land_player = AudioStreamPlayer.new()
	_land_player.name = "LandingImpactPlayer"
	_land_player.bus = _safe_bus("Footsteps")
	add_child(_land_player)

	_voice_player = AudioStreamPlayer.new()
	_voice_player.name = "VoiceEffortPlayer"
	_voice_player.bus = _safe_bus("WorldSFX")
	add_child(_voice_player)

	_breath_player = AudioStreamPlayer.new()
	_breath_player.name = "BreathPlayer"
	_breath_player.bus = _safe_bus("WorldSFX")
	add_child(_breath_player)

	_heart_player = AudioStreamPlayer.new()
	_heart_player.name = "HeartbeatPlayer"
	_heart_player.bus = _safe_bus("Threats")
	add_child(_heart_player)

	_ui_player = AudioStreamPlayer.new()
	_ui_player.name = "UISfxPlayer"
	_ui_player.bus = _safe_bus("UI")
	add_child(_ui_player)

	for i in SFX_POOL_SIZE:
		var p3 := AudioStreamPlayer3D.new()
		p3.name = "WorldSFX3D_%d" % i
		p3.bus = _safe_bus("WorldSFX")
		configure_spatial_player(p3, 10.0, 58.0, 6200.0, -20.0, 1.15, false)
		add_child(p3)
		_sfx_pool.append(p3)
		_sfx_pool_meta.append({"base_vol": 0.0, "occ": 0.0})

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
			# Bulletproof restart if WAV import loop_end isn't set
			ap.finished.connect(func():
				if is_instance_valid(ap):
					ap.play()
			)
			add_child(ap)
			ap.play()
			_loop_players[String(k)] = ap

	var river_stream := _try_load_audio(AMBIENCE_DIR + "river_rush")
	if river_stream != null:
		_river_player = AudioStreamPlayer3D.new()
		_river_player.name = "RiverSpatial3D"
		_river_player.bus = _safe_bus("Ambience")
		_river_player.stream = river_stream
		configure_spatial_player(_river_player, 14.0, 78.0, 5800.0, -20.0, 1.2, false)
		_river_player.volume_db = -60.0
		_river_player.finished.connect(func():
			if is_instance_valid(_river_player):
				_river_player.play()
		)
		add_child(_river_player)
		_river_player.play()


func _physics_process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return

	_sync_listener_transform()
	_step_shelter_and_critical_muffle(delta)
	_step_spatial_occlusion(delta)
	_step_footsteps_and_gear()
	_step_breathing_and_heartbeat(delta)
	_step_weather_and_ambience(delta)
	_step_healthy_canopy_wildlife_sfx(delta)


func _exit_tree() -> void:
	if _listener != null and is_instance_valid(_listener):
		_listener.clear_current()


func _sync_listener_transform() -> void:
	if _listener == null or _player == null or not is_instance_valid(_player):
		return
	var ear_y: float = 1.00 if _player.is_crouching_now else 1.56
	_listener.global_position = _player.global_position + Vector3(0.0, ear_y, 0.0)
	var yaw: float = _player.camera_pivot.global_rotation.y if (_player.camera_pivot != null and is_instance_valid(_player.camera_pivot)) else _player.global_rotation.y
	var pitch: float = _player.camera_pivot.global_rotation.x * 0.25 if (_player.camera_pivot != null and is_instance_valid(_player.camera_pivot)) else 0.0
	_listener.global_rotation = Vector3(pitch, yaw, 0.0)


func get_listener_local_pos() -> Vector3:
	if _listener != null and is_instance_valid(_listener):
		return _listener.global_position
	if _player != null and is_instance_valid(_player):
		return _player.global_position + Vector3(0.0, 1.56, 0.0)
	return Vector3.ZERO


func sample_occlusion_to(source_local_pos: Vector3) -> float:
	if _player == null or not is_instance_valid(_player) or _player.get_world_3d() == null:
		return 0.0
	var space := _player.get_world_3d().direct_space_state
	if space == null:
		return 0.0
	var from_p := get_listener_local_pos()
	var dir := source_local_pos - from_p
	var dist := dir.length()
	if dist < 1.2:
		return 0.0
	# End slightly short of source so the emitter's own collider (radio box, generator, van door) doesn't occlude itself
	var to_p := from_p + dir.normalized() * (dist - 0.85)
	var q := PhysicsRayQueryParameters3D.create(from_p, to_p)
	q.exclude = [_player.get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return 0.0
	return 1.0


func _step_spatial_occlusion(delta: float) -> void:
	_occ_timer -= delta
	var run_rays := (_occ_timer <= 0.0)
	if run_rays:
		_occ_timer = 0.14
	var lerp_t := clampf(delta * 8.0, 0.04, 1.0)

	for i in range(_sfx_pool.size()):
		var p3: AudioStreamPlayer3D = _sfx_pool[i]
		if p3 == null or not is_instance_valid(p3) or not p3.playing:
			continue
		var meta: Dictionary = _sfx_pool_meta[i]
		if run_rays:
			meta["tgt_occ"] = sample_occlusion_to(p3.global_position)
		var cur_occ := lerpf(float(meta.get("occ", 0.0)), float(meta.get("tgt_occ", 0.0)), lerp_t)
		meta["occ"] = cur_occ
		_sfx_pool_meta[i] = meta
		p3.attenuation_filter_cutoff_hz = lerpf(6200.0, 1050.0, cur_occ)
		p3.volume_db = float(meta.get("base_vol", 0.0)) - 7.5 * cur_occ

	var dead_sids: Array = []
	for sid in _gen_hum_players:
		var rec: Dictionary = _gen_hum_players[sid]
		var gp: AudioStreamPlayer3D = rec.get("player", null)
		if gp == null or not is_instance_valid(gp):
			dead_sids.append(sid)
			continue
		if run_rays:
			rec["tgt_occ"] = sample_occlusion_to(gp.global_position)
		var g_occ := lerpf(float(rec.get("occ", 0.0)), float(rec.get("tgt_occ", 0.0)), lerp_t)
		rec["occ"] = g_occ
		_gen_hum_players[sid] = rec
		gp.attenuation_filter_cutoff_hz = lerpf(4200.0, 880.0, g_occ)
		gp.volume_db = -14.0 - 8.5 * g_occ
	for dsid in dead_sids:
		_gen_hum_players.erase(dsid)


func sync_generator_hum(site_id: int, anchor_node: Node3D) -> void:
	if anchor_node == null or not is_instance_valid(anchor_node):
		return
	if _gen_hum_players.has(site_id):
		var old_p: AudioStreamPlayer3D = _gen_hum_players[site_id].get("player", null)
		if old_p != null and is_instance_valid(old_p):
			if not old_p.playing and old_p.stream != null:
				old_p.play()
			return
	var hum_bank: Array = _sfx_banks.get("van_warning", [])
	if hum_bank.is_empty():
		return
	var p3 := AudioStreamPlayer3D.new()
	p3.name = "GeneratorHum3D_%d" % site_id
	p3.bus = _safe_bus("WorldSFX")
	p3.stream = hum_bank[0] as AudioStream
	p3.pitch_scale = 0.34
	p3.volume_db = -14.0
	p3.position = Vector3(0.0, 1.1, 0.0)
	configure_spatial_player(p3, 5.5, 34.0, 4200.0, -22.0, 1.15, false)
	p3.finished.connect(func():
		if is_instance_valid(p3):
			p3.play()
	)
	anchor_node.add_child(p3)
	p3.play()
	_gen_hum_players[site_id] = {"player": p3, "occ": 0.0, "tgt_occ": 0.0}


func _step_healthy_canopy_wildlife_sfx(delta: float) -> void:
	if _sampler == null or _origin == null or _player == null:
		return
	_bird_timer -= delta
	if _bird_timer > 0.0:
		return
	_bird_timer = randf_range(20.0, 36.0)
	var wpos := _origin.local_to_world(_player.global_position)
	var sp := _sampler.sample_point(wpos.x, wpos.z)
	var b_spec := BiomeRegistry.get_spec(int(sp.get("biome_id", 0)))
	if float(b_spec.get("blight", 1.0)) >= 0.28:
		return # Blighted Chalk Stands & Burn Scars remain eerily silent
	if _clock != null and _clock._wind_speed_cur > 11.5:
		return
	var btag := "wildlife_birds" if randf() < 0.55 else "wildlife_breeze"
	if _sfx_banks.has(btag):
		var ang := randf_range(0.0, TAU)
		var pos3 := _player.global_position + Vector3(cos(ang) * 28.0, 8.0, sin(ang) * 28.0)
		play_world_sfx_3d(btag, pos3, -10.0)


func _step_shelter_and_critical_muffle(delta: float) -> void:
	if force_sheltered:
		_indoor_target = 1.0
	else:
		_ray_timer -= delta
		if _ray_timer <= 0.0:
			_ray_timer = 0.25
			var space := _player.get_world_3d().direct_space_state
			if space != null:
				var from_p: Vector3 = _player.global_position + Vector3(0.0, 1.5, 0.0)
				# 5-ray upper hemisphere check avoids flickering under single branches & fades doorways smoothly
				var rays: Array[Vector3] = [
					Vector3(0.0, 8.0, 0.0),
					Vector3(4.5, 5.5, 0.0),
					Vector3(-4.5, 5.5, 0.0),
					Vector3(0.0, 5.5, 4.5),
					Vector3(0.0, 5.5, -4.5),
				]
				var hits: float = 0.0
				for off in rays:
					var q := PhysicsRayQueryParameters3D.create(from_p, from_p + off)
					q.exclude = [_player.get_rid()]
					if not space.intersect_ray(q).is_empty():
						hits += 1.0
				_indoor_target = clampf(hits / float(rays.size()), 0.0, 1.0)
				# Direct overhead roof strongly boosts shelter state even near an open doorway
				if hits >= 1.0:
					var q_up := PhysicsRayQueryParameters3D.create(from_p, from_p + Vector3(0.0, 8.0, 0.0))
					q_up.exclude = [_player.get_rid()]
					if not space.intersect_ray(q_up).is_empty():
						_indoor_target = maxf(_indoor_target, 0.78)

	_indoor_factor = lerpf(_indoor_factor, _indoor_target, clampf(delta * 4.5, 0.02, 1.0))

	var crit_muffle: float = 0.0
	if _inventory != null and _inventory.health < 25.0:
		crit_muffle = maxf(crit_muffle, clampf((25.0 - _inventory.health) / 20.0, 0.0, 1.0))
	if dread_level > 0.70:
		crit_muffle = maxf(crit_muffle, clampf((dread_level - 0.70) / 0.30, 0.0, 1.0))

	var muffle: float = maxf(_indoor_factor, crit_muffle * 0.85)
	if _amb_lpf != null:
		_amb_lpf.cutoff_hz = lerpf(20500.0, 1250.0, muffle)
	if _wx_lpf != null:
		_wx_lpf.cutoff_hz = lerpf(20500.0, 840.0, muffle)
	if _foot_rev != null:
		_foot_rev.wet = lerpf(0.0, 0.22, _indoor_factor)
	if _sfx_rev != null:
		_sfx_rev.wet = lerpf(0.0, 0.24, _indoor_factor)


func _step_breathing_and_heartbeat(delta: float) -> void:
	var target_exert: float = 0.0
	if _player.is_sprinting_now:
		target_exert = 0.85 + clampf(_player.current_slope_deg / 40.0, 0.0, 0.15)
	elif _player.is_moving_now and _player.current_slope_deg > 16.0:
		target_exert = 0.42
	if _inventory != null and _inventory.energy < 40.0:
		target_exert = maxf(target_exert, clampf((40.0 - _inventory.energy) / 40.0, 0.0, 1.0))

	var rate: float = 0.45 if target_exert > _exertion else 0.18
	_exertion = lerpf(_exertion, target_exert, clampf(delta * rate, 0.005, 1.0))

	var is_freezing: bool = (_inventory != null and _inventory.warmth < 32.0)

	_breath_timer -= delta
	if _breath_timer <= 0.0 and _breath_player != null and not _breath_player.playing:
		if _exertion > 0.32 and _voice_banks.has("breath_exertion"):
			_play_voice_clip(_breath_player, "breath_exertion", lerpf(-14.0, -3.5, _exertion), randf_range(0.94, 1.08))
			_breath_timer = lerpf(2.2, 0.95, _exertion)
		elif is_freezing and _voice_banks.has("breath_cold"):
			var cold_t: float = clampf((32.0 - _inventory.warmth) / 32.0, 0.0, 1.0)
			_play_voice_clip(_breath_player, "breath_cold", lerpf(-13.0, -4.5, cold_t), randf_range(0.95, 1.05))
			_breath_timer = lerpf(3.4, 1.6, cold_t)
		elif _voice_banks.has("breath_normal") and _exertion > 0.12:
			_play_voice_clip(_breath_player, "breath_normal", -17.0, randf_range(0.96, 1.04))
			_breath_timer = randf_range(3.6, 5.2)
		else:
			_breath_timer = 1.2

	_cough_timer -= delta
	if _cough_timer <= 0.0:
		_cough_timer = randf_range(22.0, 48.0)
		if (_current_surface == "ash" or is_freezing) and _voice_banks.has("cough") and _voice_player != null and not _voice_player.playing:
			_play_voice_clip(_voice_player, "cough", -7.5, randf_range(0.94, 1.04))

	if _heartbeat_clip != null and _heart_player != null:
		var stress: float = clampf(dread_level, 0.0, 1.0)
		if _inventory != null:
			if _inventory.health < 45.0:
				stress = maxf(stress, clampf((45.0 - _inventory.health) / 40.0, 0.0, 1.0))
			if _inventory.warmth < 25.0:
				stress = maxf(stress, clampf((25.0 - _inventory.warmth) / 25.0, 0.0, 0.85))
		if stress > 0.08:
			var dread_scale: float = GameSettingsService.get_service().dread_audio_scale
			_heart_timer -= delta
			if _heart_timer <= 0.0:
				var bpm: float = lerpf(64.0, 134.0, stress)
				_heart_timer = 60.0 / bpm
				_heart_player.stream = _heartbeat_clip
				_heart_player.volume_db = lerpf(-22.0, 1.0, stress * dread_scale)
				_heart_player.pitch_scale = lerpf(0.92, 1.14, stress)
				_heart_player.play()
		else:
			_heart_timer = 0.25


func _step_footsteps_and_gear() -> void:
	if _player.flashlight_enabled != _last_flashlight_on:
		_last_flashlight_on = _player.flashlight_enabled
		play_gear_sfx("flashlight_click", -2.0)

	var cur_pos: Vector3 = _player.global_position
	var horiz_d: float = Vector2(cur_pos.x - _last_local_pos.x, cur_pos.z - _last_local_pos.z).length()
	_last_local_pos = cur_pos

	if horiz_d > 5.0:
		return

	if _player.is_on_floor() and horiz_d > 0.002 and not _player.controls_locked:
		var spd: float = _player.current_horiz_speed
		var is_crouch: bool = _player.is_crouching_now
		var is_sprint: bool = _player.is_sprinting_now
		var stride_len: float = CROUCH_STRIDE_M if is_crouch else lerpf(WALK_STRIDE_M, SPRINT_STRIDE_M, clampf((spd - _player.walk_speed) / maxf(0.1, _player.sprint_speed - _player.walk_speed), 0.0, 1.0))
		_stride_accum += horiz_d
		if _stride_accum >= stride_len:
			_stride_accum -= stride_len
			_current_surface = _detect_surface_tag()
			_play_dynamic_footstep(_current_surface, spd, is_crouch, is_sprint, _player.current_slope_deg)
	else:
		_stride_accum = minf(_stride_accum, 0.55)


func _detect_surface_tag() -> String:
	var space := _player.get_world_3d().direct_space_state
	if space != null:
		var from_p: Vector3 = _player.global_position + Vector3(0.0, 0.35, 0.0)
		var to_p: Vector3 = _player.global_position + Vector3(0.0, -0.45, 0.0)
		var q := PhysicsRayQueryParameters3D.create(from_p, to_p)
		q.exclude = [_player.get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var col_obj: Node = hit.get("collider") as Node
			var tag_from_col: String = _infer_surface_from_node_hierarchy(col_obj)
			if not tag_from_col.is_empty():
				return tag_from_col

	if _clock != null and _clock.snow_cover >= 0.42:
		return "snow"
	if _sampler == null or _origin == null:
		return "forest"

	var wp: Vector3 = _origin.local_to_world(_player.global_position)
	var road_info: Dictionary = _sampler.get_road_info(wp.x, wp.z)
	if float(road_info.get("road_dist", 9999.0)) < float(road_info.get("road_hw", 0.0)):
		return "asphalt" if int(road_info.get("road_kind", 0)) == WorldBlueprint.RouteKind.HIGHWAY_PAVED else "gravel"

	var riv_info: Dictionary = _sampler.get_river_info(wp.x, wp.z)
	if float(riv_info.get("dist", 9999.0)) < float(riv_info.get("half_width", 0.0)) * 1.15:
		return "water"

	var sp: Dictionary = _sampler.sample_point(wp.x, wp.z)
	var bid: int = int(sp.get("biome_id", 0))
	return String(BiomeRegistry.get_spec(bid).get("surface_tag", "forest"))


func _infer_surface_from_node_hierarchy(n: Node) -> String:
	var cur: Node = n
	var depth: int = 0
	while cur != null and depth < 4:
		var nm: String = cur.name.to_lower()
		if nm.contains("terrain") or nm.contains("chunk"):
			return ""
		if nm.contains("wood") or nm.contains("plank") or nm.contains("cabin") or nm.contains("deck") or nm.contains("bridge") or nm.contains("porch") or nm.contains("shed") or nm.contains("outpost"):
			return "wood"
		if nm.contains("metal") or nm.contains("tower") or nm.contains("van") or nm.contains("wagon") or nm.contains("vehicle") or nm.contains("truck") or nm.contains("rail") or nm.contains("bunker") or nm.contains("roof"):
			return "metal"
		if nm.contains("concrete") or nm.contains("barrier") or nm.contains("asphalt") or nm.contains("slab"):
			return "asphalt"
		cur = cur.get_parent()
		depth += 1
	return ""


func _pick_surface_clip(surface_tag: String, motion_type: String) -> AudioStream:
	var key: String = surface_tag if _footstep_banks.has(surface_tag) else "forest"
	if not _footstep_banks.has(key):
		return null
	var entry: Dictionary = _footstep_banks[key]
	var bank: Array = entry.get(motion_type, [])
	if bank.is_empty():
		bank = entry.get("walk", [])
	if bank.is_empty():
		bank = entry.get("flat", [])
	if bank.is_empty():
		return null

	var cache_k: String = key + ":" + motion_type
	var count: int = bank.size()
	if count == 1:
		return bank[0] as AudioStream
	var prev: int = int(_last_clip_idx.get(cache_k, -1))
	var idx: int = randi() % count
	if idx == prev:
		idx = (idx + 1 + (randi() % maxi(1, count - 1))) % count
	_last_clip_idx[cache_k] = idx
	return bank[idx] as AudioStream


func _play_foot_clip(clip: AudioStream, vol_db: float, pitch: float) -> void:
	if clip == null or _foot_players.is_empty():
		return
	var fp: AudioStreamPlayer = _foot_players[_foot_idx % _foot_players.size()]
	_foot_idx += 1
	fp.stream = clip
	fp.volume_db = vol_db
	fp.pitch_scale = clampf(pitch, 0.65, 1.45)
	fp.play()


func _play_voice_clip(player_node: AudioStreamPlayer, bank_key: String, vol_db: float, pitch: float) -> void:
	var bank: Array = _voice_banks.get(bank_key, [])
	if bank.is_empty() or player_node == null:
		return
	var cache_k: String = "v:" + bank_key
	var count: int = bank.size()
	var prev: int = int(_last_clip_idx.get(cache_k, -1))
	var idx: int = randi() % count
	if count > 1 and idx == prev:
		idx = (idx + 1) % count
	_last_clip_idx[cache_k] = idx
	player_node.stream = bank[idx] as AudioStream
	player_node.volume_db = vol_db
	player_node.pitch_scale = pitch
	player_node.play()


func play_voice_tag(bank_key: String, vol_db: float = -4.0, pitch: float = 1.0) -> void:
	_play_voice_clip(_voice_player, bank_key, vol_db, pitch)


func _play_dynamic_footstep(surface_tag: String, horiz_speed: float, is_crouch: bool, is_sprint: bool, slope_deg: float) -> void:
	var motion_type: String = "run" if is_sprint else "walk"
	var clip: AudioStream = _pick_surface_clip(surface_tag, motion_type)
	if clip == null:
		return

	var speed_t: float = clampf((horiz_speed - 0.8) / 3.8, 0.0, 1.0)
	var slope_weight: float = clampf(slope_deg / 38.0, 0.0, 1.0)

	var vol_db: float
	var pitch: float
	if is_crouch:
		vol_db = lerpf(-12.5, -8.5, speed_t) + randf_range(-1.0, 0.8)
		pitch = randf_range(0.84, 0.95)
	elif is_sprint:
		vol_db = lerpf(1.5, 4.2, speed_t) + slope_weight * 0.8 + randf_range(-0.9, 0.9)
		pitch = randf_range(1.02, 1.15) - slope_weight * 0.04
	else:
		vol_db = lerpf(-4.0, 0.2, speed_t) + slope_weight * 0.6 + randf_range(-1.2, 1.0)
		pitch = randf_range(0.93, 1.06) - slope_weight * 0.03

	_play_foot_clip(clip, vol_db, pitch)

	if is_sprint and _sfx_banks.has("pickup") and randf() < 0.45:
		play_gear_sfx("pickup", -14.5 + randf_range(-1.5, 1.0), randf_range(1.05, 1.22))


func _on_player_jumped(from_crouch: bool) -> void:
	_current_surface = _detect_surface_tag()
	var clip: AudioStream = _pick_surface_clip(_current_surface, "jump")
	if clip != null:
		_play_foot_clip(clip, -2.0 if from_crouch else 1.5, randf_range(1.06, 1.18))
	if _sfx_banks.has("pickup"):
		play_gear_sfx("pickup", -11.0, randf_range(1.12, 1.26))
	if _voice_banks.has("jump_effort") and _voice_player != null and not _voice_player.playing and randf() < 0.55:
		_play_voice_clip(_voice_player, "jump_effort", -8.0, randf_range(0.95, 1.06))


func _on_player_landed(impact_speed: float, fall_height_m: float) -> void:
	_current_surface = _detect_surface_tag()
	var severity: float = clampf(maxf((impact_speed - 2.0) / 8.5, fall_height_m / 3.5), 0.0, 1.0)

	var clip1: AudioStream = _pick_surface_clip(_current_surface, "jump")
	if clip1 != null:
		var surf_vol: float = lerpf(-3.5, 4.5, severity)
		var surf_pitch: float = lerpf(1.02, 0.78, severity) + randf_range(-0.04, 0.04)
		_play_foot_clip(clip1, surf_vol, surf_pitch)

	if severity > 0.28 and _sfx_banks.has("land_heavy") and _land_player != null:
		var bank: Array = _sfx_banks["land_heavy"]
		_land_player.stream = bank[randi() % bank.size()] as AudioStream
		_land_player.volume_db = lerpf(-8.0, 4.0, severity)
		_land_player.pitch_scale = lerpf(1.12, 0.78, severity)
		_land_player.play()
	elif severity <= 0.28:
		var clip2: AudioStream = _pick_surface_clip(_current_surface, "walk")
		if clip2 != null:
			get_tree().create_timer(0.065).timeout.connect(func():
				if is_instance_valid(self):
					_play_foot_clip(clip2, -6.0, randf_range(0.92, 1.04))
			)

	if impact_speed > 7.5 and _voice_banks.has("land_pain") and _voice_player != null:
		_play_voice_clip(_voice_player, "land_pain", lerpf(-5.0, 1.0, severity), randf_range(0.94, 1.04))


func _on_player_crouch_changed(crouching: bool) -> void:
	if _sfx_banks.has("pickup"):
		play_gear_sfx("pickup", -12.0, 0.86 if crouching else 1.12)


func on_player_landed_heavy(impact_speed: float) -> void:
	if _player != null and not _player.has_signal("landed"):
		_on_player_landed(impact_speed, impact_speed * 0.35)


func _step_weather_and_ambience(delta: float) -> void:
	if _clock == null:
		return
	var w: int = _clock.weather
	var dark: float = _clock.get_darkness_factor()
	var shelter_att: float = -7.5 * _indoor_factor

	var targets := {
		"rain_light": -60.0,
		"rain_heavy": -60.0,
		"blizzard_wind": -60.0,
		"forest_wind": -12.0,
		"night_forest": lerpf(-60.0, -11.0, smoothstep(0.45, 0.85, dark)),
	}

	match w:
		WorldClockWeather.WeatherState.DRIZZLE:
			targets["rain_light"] = -8.0 + shelter_att
			targets["forest_wind"] = -14.0
		WorldClockWeather.WeatherState.HEAVY_RAIN:
			targets["rain_heavy"] = -5.5 + shelter_att
			targets["forest_wind"] = -10.0
		WorldClockWeather.WeatherState.SLEET:
			targets["rain_heavy"] = -7.5 + shelter_att
			targets["blizzard_wind"] = -11.0 + shelter_att
		WorldClockWeather.WeatherState.WINTER_BLIZZARD:
			targets["blizzard_wind"] = -4.5 + shelter_att
			targets["forest_wind"] = -16.0
		WorldClockWeather.WeatherState.DENSE_FOG:
			targets["forest_wind"] = -15.0
		WorldClockWeather.WeatherState.CLEAR_SKIES, WorldClockWeather.WeatherState.PARTLY_CLOUDY:
			targets["forest_wind"] = -13.0

	var fade_t: float = clampf(delta * 2.2, 0.02, 1.0)
	for k in _loop_players:
		var ap: AudioStreamPlayer = _loop_players[k] as AudioStreamPlayer
		if is_instance_valid(ap):
			var tgt_db: float = float(targets.get(k, -60.0))
			ap.volume_db = lerpf(ap.volume_db, tgt_db, fade_t)
			if not ap.playing and tgt_db > -55.0:
				ap.play()

	if _river_player != null and is_instance_valid(_river_player) and _sampler != null and _origin != null:
		var wp: Vector3 = _origin.local_to_world(_player.global_position)
		var rinfo: Dictionary = _sampler.get_river_info(wp.x, wp.z)
		var rdist: float = float(rinfo.get("dist", 9999.0))
		if rdist < 75.0:
			var cp: Vector2 = rinfo.get("closest", Vector2(wp.x, wp.z))
			var sp_r: Dictionary = _sampler.sample_point(cp.x, cp.y)
			var water_y: float = float(sp_r.get("river_water_y", wp.y - 0.5))
			var tgt_world := Vector3(cp.x, water_y + 0.35, cp.y)
			var tgt_local: Vector3 = _origin.world_to_local(tgt_world)
			if not _river_pos_valid or _river_player.global_position.distance_to(tgt_local) > 35.0:
				_river_player.global_position = tgt_local
				_river_pos_valid = true
			else:
				_river_player.global_position = _river_player.global_position.lerp(tgt_local, clampf(delta * 6.0, 0.05, 1.0))
			_river_occ = lerpf(_river_occ, sample_occlusion_to(_river_player.global_position), clampf(delta * 5.0, 0.04, 1.0))
			_river_player.attenuation_filter_cutoff_hz = lerpf(5800.0, 950.0, maxf(_river_occ, _indoor_factor * 0.75))
			var r_vol: float = lerpf(0.0, -34.0, clampf(rdist / 75.0, 0.0, 1.0)) + shelter_att * 0.5 - _river_occ * 6.0
			_river_player.volume_db = lerpf(_river_player.volume_db, r_vol, fade_t)
			if not _river_player.playing:
				_river_player.play()
		else:
			_river_pos_valid = false
			_river_player.volume_db = lerpf(_river_player.volume_db, -60.0, fade_t)


func play_gear_sfx(tag: String, volume_db: float = 0.0, pitch_override: float = -1.0) -> void:
	var bank: Array = _sfx_banks.get(tag, [])
	if bank.is_empty() or _gear_players.is_empty():
		return
	var gp: AudioStreamPlayer = _gear_players[_gear_idx % _gear_players.size()]
	_gear_idx += 1
	gp.stream = bank[randi() % bank.size()] as AudioStream
	gp.pitch_scale = pitch_override if pitch_override > 0.0 else randf_range(0.95, 1.05)
	gp.volume_db = volume_db
	gp.play()
	if volume_db >= -8.0:
		_emit_sfx_caption(tag)


func play_world_sfx_3d(tag: String, local_pos: Vector3, volume_db: float = 2.0) -> void:
	var bank: Array = _sfx_banks.get(tag, [])
	if bank.is_empty() or _sfx_pool.is_empty():
		return
	var slot_idx: int = _sfx_pool_idx % _sfx_pool.size()
	var p3: AudioStreamPlayer3D = _sfx_pool[slot_idx]
	_sfx_pool_idx += 1
	var occ := sample_occlusion_to(local_pos)
	_sfx_pool_meta[slot_idx] = {"base_vol": volume_db, "occ": occ, "tgt_occ": occ}
	p3.global_position = local_pos
	p3.stream = bank[randi() % bank.size()] as AudioStream
	p3.pitch_scale = randf_range(0.95, 1.05)
	p3.attenuation_filter_cutoff_hz = lerpf(6200.0, 1050.0, occ)
	p3.volume_db = volume_db - 7.5 * occ
	p3.play()
	if _player == null or _player.global_position.distance_to(local_pos) <= 28.0:
		_emit_sfx_caption(tag)


func _emit_sfx_caption(tag: String) -> void:
	if not SFX_CAPTIONS.has(tag):
		return
	var now_ms: int = Time.get_ticks_msec()
	var prev_ms: int = int(_caption_cooldowns.get(tag, -10000))
	if now_ms - prev_ms < 1400:
		return
	_caption_cooldowns[tag] = now_ms
	UISettingsState.get_state().emit_caption("SFX", String(SFX_CAPTIONS[tag]), "sfx", 2.4)


func play_ui_sfx(tag: String, volume_db: float = -2.0) -> void:
	if tag == "ui_hover":
		var now_ms: int = Time.get_ticks_msec()
		if now_ms - _last_ui_hover_ms < 55:
			return
		_last_ui_hover_ms = now_ms
	var bank: Array = _sfx_banks.get(tag, [])
	if bank.is_empty() or _ui_player == null:
		return
	_ui_player.stream = bank[randi() % bank.size()] as AudioStream
	_ui_player.pitch_scale = randf_range(0.98, 1.02)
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