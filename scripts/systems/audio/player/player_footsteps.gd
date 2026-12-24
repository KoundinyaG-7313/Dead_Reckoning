class_name PlayerFootsteps
extends RefCounted

# Detects ground surface materials, accumulates stride distance, and plays
# motion-aware footstep, jump, landing, and crouch foley clips.

const CROUCH_STRIDE_M: float = 1.05
const WALK_STRIDE_M: float = 1.48
const SPRINT_STRIDE_M: float = 1.95

var _last_local_pos: Vector3 = Vector3.ZERO
var _stride_accum: float = 0.0
var _last_flashlight_on: bool = true
var _current_surface: String = "forest"
var _foot_idx: int = 0
var _last_clip_idx: Dictionary = {}


func reset_for_player(player: ThirdPersonPlayer) -> void:
	if player != null and is_instance_valid(player):
		_last_local_pos = player.global_position
		_last_flashlight_on = player.flashlight_enabled


func get_current_surface() -> String:
	return _current_surface


func step_footsteps_and_gear(
	player: ThirdPersonPlayer,
	sampler: TerrainSampler,
	origin: FloatingOrigin,
	clock: WorldClockWeather,
	footstep_banks: Dictionary,
	sfx_banks: Dictionary,
	foot_players: Array[AudioStreamPlayer],
	gear_audio: PlayerGearAudio,
	gear_players: Array[AudioStreamPlayer],
	captions: AudioCaptionManager
) -> void:
	if player.flashlight_enabled != _last_flashlight_on:
		_last_flashlight_on = player.flashlight_enabled
		gear_audio.play_gear_sfx(AudioEvent.create_gear("flashlight_click", -2.0), sfx_banks, gear_players, captions)

	var cur_pos: Vector3 = player.global_position
	var horiz_d: float = Vector2(cur_pos.x - _last_local_pos.x, cur_pos.z - _last_local_pos.z).length()
	_last_local_pos = cur_pos

	if horiz_d > 5.0:
		return

	if player.is_on_floor() and horiz_d > 0.002 and not player.controls_locked:
		var spd: float = player.current_horiz_speed
		var is_crouch: bool = player.is_crouching_now
		var is_sprint: bool = player.is_sprinting_now
		var stride_len: float = CROUCH_STRIDE_M if is_crouch else lerpf(WALK_STRIDE_M, SPRINT_STRIDE_M, clampf((spd - player.walk_speed) / maxf(0.1, player.sprint_speed - player.walk_speed), 0.0, 1.0))
		_stride_accum += horiz_d
		if _stride_accum >= stride_len:
			_stride_accum -= stride_len
			_current_surface = detect_surface_tag(player, sampler, origin, clock)
			play_dynamic_footstep(
				_current_surface,
				spd,
				is_crouch,
				is_sprint,
				player.current_slope_deg,
				footstep_banks,
				sfx_banks,
				foot_players,
				gear_audio,
				gear_players,
				captions
			)
	else:
		_stride_accum = minf(_stride_accum, 0.55)


static func detect_surface_tag(
	player: ThirdPersonPlayer,
	sampler: TerrainSampler,
	origin: FloatingOrigin,
	clock: WorldClockWeather
) -> String:
	if player == null or not is_instance_valid(player):
		return "forest"
	var space := player.get_world_3d().direct_space_state if player.get_world_3d() != null else null
	if space != null:
		var from_p: Vector3 = player.global_position + Vector3(0.0, 0.35, 0.0)
		var to_p: Vector3 = player.global_position + Vector3(0.0, -0.45, 0.0)
		var q := PhysicsRayQueryParameters3D.create(from_p, to_p)
		q.exclude = [player.get_rid()]
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty():
			var col_obj: Node = hit.get("collider") as Node
			var tag_from_col: String = infer_from_node_hierarchy(col_obj)
			if not tag_from_col.is_empty():
				return tag_from_col

	if clock != null and clock.snow_cover >= 0.42:
		return "snow"
	if sampler == null or origin == null:
		return "forest"

	var wp: Vector3 = origin.local_to_world(player.global_position)
	var sample: TerrainSampleData = TerrainSampleData.from_dict(sampler.sample_point(wp.x, wp.z))
	if sample.is_on_road():
		return "asphalt" if sample.road_kind == WorldBlueprint.RouteKind.HIGHWAY_PAVED else "gravel"
	if sample.is_in_river():
		return "water"
	return String(BiomeRegistry.get_spec(sample.biome_id).get("surface_tag", "forest"))


static func infer_from_node_hierarchy(n: Node) -> String:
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


func pick_surface_clip(footstep_banks: Dictionary, surface_tag: String, motion_type: String) -> AudioStream:
	var key: String = surface_tag if footstep_banks.has(surface_tag) else "forest"
	if not footstep_banks.has(key):
		return null
	var entry: Dictionary = footstep_banks[key]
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


func play_foot_clip(foot_players: Array[AudioStreamPlayer], clip: AudioStream, vol_db: float, pitch: float) -> void:
	if clip == null or foot_players.is_empty():
		return
	var fp: AudioStreamPlayer = foot_players[_foot_idx % foot_players.size()]
	_foot_idx += 1
	fp.stream = clip
	fp.volume_db = vol_db
	fp.pitch_scale = clampf(pitch, 0.65, 1.45)
	fp.play()


func play_dynamic_footstep(
	surface_tag: String,
	horiz_speed: float,
	is_crouch: bool,
	is_sprint: bool,
	slope_deg: float,
	footstep_banks: Dictionary,
	sfx_banks: Dictionary,
	foot_players: Array[AudioStreamPlayer],
	gear_audio: PlayerGearAudio,
	gear_players: Array[AudioStreamPlayer],
	captions: AudioCaptionManager
) -> void:
	var motion_type: String = "run" if is_sprint else "walk"
	var clip: AudioStream = pick_surface_clip(footstep_banks, surface_tag, motion_type)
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

	play_foot_clip(foot_players, clip, vol_db, pitch)

	if is_sprint and sfx_banks.has("pickup") and randf() < 0.45:
		gear_audio.play_gear_sfx(AudioEvent.create_gear("pickup", -14.5 + randf_range(-1.5, 1.0), randf_range(1.05, 1.22)), sfx_banks, gear_players, captions)


func on_player_jumped(
	from_crouch: bool,
	player: ThirdPersonPlayer,
	sampler: TerrainSampler,
	origin: FloatingOrigin,
	clock: WorldClockWeather,
	footstep_banks: Dictionary,
	sfx_banks: Dictionary,
	voice_banks: Dictionary,
	pool: AudioPool,
	gear_audio: PlayerGearAudio,
	phys_audio: PlayerPhysiologicalAudio,
	captions: AudioCaptionManager
) -> void:
	_current_surface = detect_surface_tag(player, sampler, origin, clock)
	var clip: AudioStream = pick_surface_clip(footstep_banks, _current_surface, "jump")
	if clip != null:
		play_foot_clip(pool.foot_players, clip, -2.0 if from_crouch else 1.5, randf_range(1.06, 1.18))
	if sfx_banks.has("pickup"):
		gear_audio.play_gear_sfx(AudioEvent.create_gear("pickup", -11.0, randf_range(1.12, 1.26)), sfx_banks, pool.gear_players, captions)
	if voice_banks.has("jump_effort") and pool.voice_player != null and not pool.voice_player.playing and randf() < 0.55:
		phys_audio.play_voice_clip(pool.voice_player, voice_banks, "jump_effort", -8.0, randf_range(0.95, 1.06))


func on_player_landed(
	owner_node: Node,
	impact_speed: float,
	fall_height_m: float,
	player: ThirdPersonPlayer,
	sampler: TerrainSampler,
	origin: FloatingOrigin,
	clock: WorldClockWeather,
	footstep_banks: Dictionary,
	sfx_banks: Dictionary,
	voice_banks: Dictionary,
	pool: AudioPool,
	phys_audio: PlayerPhysiologicalAudio
) -> void:
	_current_surface = detect_surface_tag(player, sampler, origin, clock)
	var severity: float = clampf(maxf((impact_speed - 2.0) / 8.5, fall_height_m / 3.5), 0.0, 1.0)

	var clip1: AudioStream = pick_surface_clip(footstep_banks, _current_surface, "jump")
	if clip1 != null:
		var surf_vol: float = lerpf(-3.5, 4.5, severity)
		var surf_pitch: float = lerpf(1.02, 0.78, severity) + randf_range(-0.04, 0.04)
		play_foot_clip(pool.foot_players, clip1, surf_vol, surf_pitch)

	if severity > 0.28 and sfx_banks.has("land_heavy") and pool.land_player != null:
		var bank: Array = sfx_banks["land_heavy"]
		pool.land_player.stream = bank[randi() % bank.size()] as AudioStream
		pool.land_player.volume_db = lerpf(-8.0, 4.0, severity)
		pool.land_player.pitch_scale = lerpf(1.12, 0.78, severity)
		pool.land_player.play()
	elif severity <= 0.28 and owner_node != null and owner_node.is_inside_tree():
		var clip2: AudioStream = pick_surface_clip(footstep_banks, _current_surface, "walk")
		if clip2 != null:
			owner_node.get_tree().create_timer(0.065).timeout.connect(func():
				if is_instance_valid(owner_node):
					play_foot_clip(pool.foot_players, clip2, -6.0, randf_range(0.92, 1.04))
			)

	if impact_speed > 7.5 and voice_banks.has("land_pain") and pool.voice_player != null:
		phys_audio.play_voice_clip(pool.voice_player, voice_banks, "land_pain", lerpf(-5.0, 1.0, severity), randf_range(0.94, 1.04))


func on_player_crouch_changed(
	crouching: bool,
	sfx_banks: Dictionary,
	gear_audio: PlayerGearAudio,
	gear_players: Array[AudioStreamPlayer],
	captions: AudioCaptionManager
) -> void:
	if sfx_banks.has("pickup"):
		gear_audio.play_gear_sfx(AudioEvent.create_gear("pickup", -12.0, 0.86 if crouching else 1.12), sfx_banks, gear_players, captions)
