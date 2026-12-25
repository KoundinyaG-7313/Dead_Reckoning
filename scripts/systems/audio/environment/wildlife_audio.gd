class_name WildlifeAudio
extends RefCounted

# Plays sparse spatial canopy bird calls inside unblighted biomes during calmer wind.

var _bird_timer: float = 12.0


func step_healthy_canopy_wildlife_sfx(
	delta: float,
	player: ThirdPersonPlayer,
	sampler: TerrainSampler,
	origin: FloatingOrigin,
	clock: WorldClockWeather,
	sfx_banks: Dictionary,
	spatial_mgr: SpatialAudioManager,
	pool: AudioPool,
	captions: AudioCaptionManager,
	suppressed: bool = false
) -> void:
	if sampler == null or origin == null or player == null or suppressed:
		return
	_bird_timer -= delta
	if _bird_timer > 0.0:
		return
	_bird_timer = randf_range(20.0, 36.0)
	var wpos: Vector3 = origin.local_to_world(player.global_position)
	var sp: Dictionary = sampler.sample_point(wpos.x, wpos.z)
	var b_spec: Dictionary = BiomeRegistry.get_spec(int(sp.get("biome_id", 0)))
	if float(b_spec.get("blight", 1.0)) >= 0.28:
		return
	if clock != null and clock.get_wind_speed() > 11.5:
		return
	var btag: String = "wildlife_birds" if randf() < 0.55 else "wildlife_breeze"
	if sfx_banks.has(btag):
		var ang: float = randf_range(0.0, TAU)
		var pos3: Vector3 = player.global_position + Vector3(cos(ang) * 28.0, 8.0, sin(ang) * 28.0)
		spatial_mgr.play_world_sfx_3d(AudioEvent.create_spatial(btag, pos3, -10.0), sfx_banks, pool, player, captions)
